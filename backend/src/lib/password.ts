import { randomBytes } from 'node:crypto';
import { hash, verify } from '@node-rs/argon2';
import { z } from 'zod';

// OWASP's Argon2id baseline: 19 MiB, 2 passes, 1 lane (Argon2id is the default).
const options = { memoryCost: 19_456, timeCost: 2, parallelism: 1 };

export const passwordSchema = z.string().min(8).max(128);

export const hashPassword = (password: string) => hash(password, options);

let decoy: Promise<string> | undefined;

/** Unknown users cost the same time as real ones, so usernames cannot be probed. */
export async function verifyPassword(stored: string | undefined, password: string): Promise<boolean> {
  decoy ??= hashPassword(randomBytes(16).toString('hex'));
  const matches = await verify(stored ?? (await decoy), password);
  return stored !== undefined && matches;
}
