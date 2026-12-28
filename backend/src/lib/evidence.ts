import type { SubmissionFlag } from '../generated/prisma/enums.ts';

/** Wider than this, the reading may be a mobile tower rather than GPS. */
export const MAX_ACCURACY_M = 100;
const MAX_FIX_AGE_MS = 5 * 60_000;
export const MAX_SUBMIT_DELAY_MS = 30 * 60_000;
/** Phone clocks drift a little; anything further ahead means a wrong clock. */
const CLOCK_TOLERANCE_MS = 2 * 60_000;

export interface PhotoEvidence {
  capturedAt: Date | null;
  accuracyM: number | null;
  locatedAt: Date | null;
  isMocked: boolean | null;
}

export const EVIDENCE_FLAGS = [
  'LOCATION_MISSING',
  'LOCATION_UNRELIABLE',
  'MOCK_LOCATION',
  'CAPTURE_TIME_GAP',
] as const satisfies readonly SubmissionFlag[];

/**
 * Shown to the administrator without holding the entry back. Weak signal and
 * photographs sent later from an area without network are ordinary here.
 */
const ADVISORY: readonly SubmissionFlag[] = ['LOCATION_UNRELIABLE', 'CAPTURE_TIME_GAP'];

export const statusFor = (flags: readonly SubmissionFlag[]): 'FLAGGED' | 'PENDING' =>
  flags.some((flag) => !ADVISORY.includes(flag)) ? 'FLAGGED' : 'PENDING';

/** Compares what the phone reported with the server's own time. Signs to look into, never proof. */
export function evidenceFlags(photo: PhotoEvidence, submittedAt: Date): SubmissionFlag[] {
  // Taken before capture details were recorded: nothing to judge.
  if (!photo.capturedAt) return [];
  const flags: SubmissionFlag[] = [];
  const captured = photo.capturedAt.getTime();

  if (photo.locatedAt === null || photo.accuracyM === null) flags.push('LOCATION_MISSING');
  else {
    if (photo.isMocked) flags.push('MOCK_LOCATION');
    const age = Math.abs(photo.locatedAt.getTime() - captured);
    if (photo.accuracyM === 0 || photo.accuracyM > MAX_ACCURACY_M || age > MAX_FIX_AGE_MS) {
      flags.push('LOCATION_UNRELIABLE');
    }
  }

  const delay = submittedAt.getTime() - captured;
  if (delay > MAX_SUBMIT_DELAY_MS || delay < -CLOCK_TOLERANCE_MS) flags.push('CAPTURE_TIME_GAP');
  return flags;
}
