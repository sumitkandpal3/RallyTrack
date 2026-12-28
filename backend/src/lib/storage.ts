import { randomUUID } from 'node:crypto';
import { createReadStream, type ReadStream } from 'node:fs';
import { mkdir, readdir, rename, rm, stat, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { config } from '../config.ts';

export type ImageSize = 'full' | 'thumb';

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const root = path.join(config.UPLOAD_DIR, 'campaigns');

/** Paths are built only from UUIDs, never from anything the client named. */
function campaignDir(campaignId: string): string {
  if (!UUID.test(campaignId)) throw new Error('Unsafe storage id');
  return path.join(root, campaignId);
}

function filePath(campaignId: string, imageId: string, size: ImageSize): string {
  if (!UUID.test(imageId)) throw new Error('Unsafe storage id');
  return path.join(campaignDir(campaignId), `${imageId}${size === 'thumb' ? '.thumb' : ''}.jpg`);
}

export async function prepareStorage(): Promise<void> {
  await mkdir(root, { recursive: true, mode: 0o750 });
}

/** Writes beside the target and renames, so a crash never leaves half a photograph. */
async function writeAtomically(target: string, data: Buffer): Promise<void> {
  const partial = `${target}.${randomUUID()}.part`;
  try {
    await writeFile(partial, data, { mode: 0o640, flush: true });
    await rename(partial, target);
  } catch (error) {
    await rm(partial, { force: true });
    throw error;
  }
}

export async function saveImage(
  campaignId: string,
  imageId: string,
  files: Record<ImageSize, Buffer>,
): Promise<void> {
  await mkdir(campaignDir(campaignId), { recursive: true, mode: 0o750 });
  await writeAtomically(filePath(campaignId, imageId, 'thumb'), files.thumb);
  await writeAtomically(filePath(campaignId, imageId, 'full'), files.full);
}

export async function removeImage(campaignId: string, imageId: string): Promise<void> {
  await rm(filePath(campaignId, imageId, 'full'), { force: true });
  await rm(filePath(campaignId, imageId, 'thumb'), { force: true });
}

export async function removeCampaignImages(campaignId: string): Promise<void> {
  await rm(campaignDir(campaignId), { recursive: true, force: true });
}

export async function openImage(
  campaignId: string,
  imageId: string,
  size: ImageSize,
): Promise<{ stream: ReadStream; bytes: number } | null> {
  const file = filePath(campaignId, imageId, size);
  const info = await stat(file).catch(() => null);
  return info ? { stream: createReadStream(file), bytes: info.size } : null;
}

/**
 * Deletes files older than the cutoff that `isKnown` does not recognise: partial
 * writes and images whose database row was never saved or is already gone.
 */
export async function sweepStrayFiles(
  olderThan: Date,
  isKnown: (imageIds: string[]) => Promise<Set<string>>,
): Promise<number> {
  let removed = 0;
  for (const campaignId of await readdir(root).catch(() => [])) {
    if (!UUID.test(campaignId)) continue;
    const dir = campaignDir(campaignId);
    const old: string[] = [];
    for (const name of await readdir(dir)) {
      const info = await stat(path.join(dir, name)).catch(() => null);
      if (info?.isFile() && info.mtime < olderThan) old.push(name);
    }
    if (old.length === 0) continue;
    const known = await isKnown([...new Set(old.map((n) => n.slice(0, 36)).filter((id) => UUID.test(id)))]);
    for (const name of old) {
      if (!name.endsWith('.part') && known.has(name.slice(0, 36))) continue;
      await rm(path.join(dir, name), { force: true });
      removed++;
    }
  }
  return removed;
}
