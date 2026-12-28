import { PrismaPg } from '@prisma/adapter-pg';
import { config } from './config.ts';
import { Prisma, PrismaClient } from './generated/prisma/client.ts';

export const db = new PrismaClient({
  adapter: new PrismaPg({ connectionString: config.DATABASE_URL, max: config.DATABASE_POOL_SIZE }),
});

export type Tx = Prisma.TransactionClient;

/** True for a unique violation, optionally only of one named constraint or index. */
export function isUniqueViolation(error: unknown, constraint?: string): boolean {
  if (!(error instanceof Prisma.PrismaClientKnownRequestError) || error.code !== 'P2002') return false;
  const meta = error.meta as
    | { driverAdapterError?: { cause?: { constraint?: { index?: string } } } }
    | undefined;
  return !constraint || meta?.driverAdapterError?.cause?.constraint?.index === constraint;
}

function isRetryable(error: unknown): boolean {
  return (
    (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2034') ||
    isUniqueViolation(error, 'uq_submission_unflagged_registration') ||
    isUniqueViolation(error, 'uq_submission_approved_registration')
  );
}

/** Runs a transaction, retrying deadlocks and lost duplicate-detection races. */
export async function withTransaction<T>(work: (tx: Tx) => Promise<T>): Promise<T> {
  for (let attempt = 1; ; attempt++) {
    try {
      return await db.$transaction(work, { maxWait: 10_000, timeout: 15_000 });
    } catch (error) {
      if (attempt >= 3 || !isRetryable(error)) throw error;
    }
  }
}

/** Serialises everyone working on the same keys until the transaction ends. */
export async function lockKeys(tx: Tx, keys: string[]): Promise<void> {
  // Sorted so two transactions can never wait on each other.
  for (const key of [...new Set(keys)].sort()) {
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${key}, 0))`;
  }
}
