import { createHash } from 'node:crypto';
import sharp from 'sharp';
import { ApiError } from '../http/errors.ts';

// Large enough to keep a number plate legible when the whole vehicle is in frame.
const FULL_EDGE = 2048;
const THUMB_EDGE = 360;
const MIN_SHORT_EDGE = 480;
const ALLOWED = new Set(['jpeg', 'png', 'webp']);

export interface ProcessedPhoto {
  full: Buffer;
  thumb: Buffer;
  width: number;
  height: number;
  sha256: string;
}

const notAPhoto = () => new ApiError(415, 'INVALID_IMAGE', 'This file is not a valid photograph.');

/**
 * Decodes and re-encodes the photograph. That proves the content really is an
 * image, and drops everything else in the file, including GPS position.
 */
export async function processPhoto(input: Buffer): Promise<ProcessedPhoto> {
  const open = () => sharp(input, { failOn: 'error', limitInputPixels: 60_000_000 });

  let shortEdge: number;
  try {
    const meta = await open().metadata();
    if (!ALLOWED.has(meta.format ?? '') || (meta.pages ?? 1) > 1) throw notAPhoto();
    shortEdge = Math.min(meta.width ?? 0, meta.height ?? 0);
  } catch {
    throw notAPhoto();
  }
  if (shortEdge < MIN_SHORT_EDGE) {
    throw new ApiError(422, 'IMAGE_TOO_SMALL', 'The photograph is too small to read the number plate.');
  }

  const resize = (edge: number, quality: number) =>
    open()
      .rotate() // Apply the EXIF orientation before that metadata is dropped.
      .resize(edge, edge, { fit: 'inside', withoutEnlargement: true })
      .flatten({ background: '#ffffff' })
      .jpeg({ quality, mozjpeg: true })
      .toBuffer({ resolveWithObject: true });

  try {
    const [full, thumb] = await Promise.all([resize(FULL_EDGE, 84), resize(THUMB_EDGE, 72)]);
    return {
      full: full.data,
      thumb: thumb.data,
      width: full.info.width,
      height: full.info.height,
      sha256: createHash('sha256').update(input).digest('hex'),
    };
  } catch {
    throw notAPhoto();
  }
}
