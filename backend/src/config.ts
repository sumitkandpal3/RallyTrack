import path from 'node:path';
import { z } from 'zod';

const bool = z.enum(['true', 'false']).transform((v) => v === 'true');

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().min(0).max(65535).default(4000),
  LOG_LEVEL: z.enum(['fatal', 'error', 'warn', 'info', 'debug', 'trace', 'silent']).default('info'),
  DATABASE_URL: z.string().min(1),
  DATABASE_POOL_SIZE: z.coerce.number().int().min(1).max(100).default(10),
  JWT_ACCESS_SECRET: z.string().min(32, 'must be at least 32 characters'),
  ACCESS_TOKEN_TTL_SECONDS: z.coerce.number().int().min(60).max(3600).default(900),
  REFRESH_TOKEN_TTL_DAYS: z.coerce.number().int().min(1).max(90).default(30),
  UPLOAD_DIR: z.string().min(1),
  MAX_UPLOAD_MB: z.coerce.number().int().min(1).max(25).default(8),
  ORPHAN_UPLOAD_HOURS: z.coerce.number().int().min(1).default(24),
  /** Number of reverse proxies in front of the API. Wrong values let clients spoof their IP. */
  TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(5).default(0),
  RATE_LIMIT_PER_MINUTE: z.coerce.number().int().min(10).default(300),
  ENABLE_API_DOCS: bool.default(false),
});

const parsed = envSchema.safeParse(process.env);
if (!parsed.success) {
  // Names and reasons only: values may be secrets.
  const reasons = parsed.error.issues.map((i) => `  ${i.path.join('.')}: ${i.message}`).join('\n');
  throw new Error(`Invalid environment configuration:\n${reasons}`);
}

const env = parsed.data;
if (env.NODE_ENV === 'production' && /change[-_ ]?me|example|secret123/i.test(env.JWT_ACCESS_SECRET)) {
  throw new Error('JWT_ACCESS_SECRET still has its placeholder value.');
}

export const config = { ...env, UPLOAD_DIR: path.resolve(env.UPLOAD_DIR) };
