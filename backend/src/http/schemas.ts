import { z } from 'zod';

// Control characters are never legitimate here, and PostgreSQL rejects NUL.
const clean = (s: string) => s.replace(/[\u0000-\u0009\u000b-\u001f\u007f]/g, ' ').trim();

export const text = (max: number) => z.string().overwrite(clean).min(1).max(max);
/** An empty string means "clear this field". */
export const optionalText = (max: number) =>
  z.string().overwrite(clean).max(max).nullish().transform((v) => (v === undefined ? undefined : v || null));

export const idParams = z.object({ id: z.uuid() });

export const pageQuery = (maxSize = 100, defaultSize = 20) => ({
  page: z.coerce.number().int().min(1).max(100_000).default(1),
  pageSize: z.coerce.number().int().min(1).max(maxSize).default(defaultSize),
});

export const queryBoolean = z.enum(['true', 'false']).transform((v) => v === 'true');

export const skipTake = (q: { page: number; pageSize: number }) => ({
  skip: (q.page - 1) * q.pageSize,
  take: q.pageSize,
});

export const timestamp = z.iso.datetime();
export const named = z.object({ id: z.uuid(), name: z.string() });
export const namedHi = named.extend({ nameHi: z.string().nullable() });
