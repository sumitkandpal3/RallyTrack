import { config } from '../config.ts';
import { db } from '../db.ts';
import { logger } from '../logger.ts';
import { removeImage, sweepStrayFiles } from '../lib/storage.ts';

const HOUR = 3_600_000;

/** Removes abandoned uploads, stray files and expired sessions. Safe to run at any time. */
export async function cleanUp(now = new Date()) {
  const cutoff = new Date(now.getTime() - config.ORPHAN_UPLOAD_HOURS * HOUR);

  // One atomic statement: a photo being attached right now is either locked
  // (we wait, then skip it) or already gone (its submission asks for a new upload).
  const orphans = await db.$queryRaw<{ id: string; campaign_id: string }[]>`
    DELETE FROM vehicle_images WHERE submission_id IS NULL AND created_at < ${cutoff}
    RETURNING id, campaign_id`;
  for (const image of orphans) await removeImage(image.campaign_id, image.id);

  const strayFiles = await sweepStrayFiles(cutoff, async (ids) => {
    const rows = await db.vehicleImage.findMany({
      where: { id: { in: ids }, purgedAt: null },
      select: { id: true },
    });
    return new Set(rows.map((r) => r.id));
  });

  // Kept a week past expiry so a replayed old token is still recognised.
  const { count: expiredTokens } = await db.refreshToken.deleteMany({
    where: { expiresAt: { lt: new Date(now.getTime() - 7 * 24 * HOUR) } },
  });
  return { orphans: orphans.length, strayFiles, expiredTokens };
}

export function scheduleCleanup(): NodeJS.Timeout {
  const run = () =>
    cleanUp().then(
      (result) => logger.info(result, 'cleanup finished'),
      (error: unknown) => logger.error({ err: error }, 'cleanup failed'),
    );
  void run();
  const timer = setInterval(run, HOUR);
  timer.unref();
  return timer;
}
