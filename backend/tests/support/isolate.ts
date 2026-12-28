import { randomUUID } from 'node:crypto';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { afterAll } from 'vitest';
import { runSql, TEMPLATE, urlFor } from './databases.ts';

const database = `rallytrack_test_${randomUUID().slice(0, 8)}`;
const uploads = mkdtempSync(path.join(tmpdir(), 'rallytrack-uploads-'));
await runSql(`CREATE DATABASE "${database}" TEMPLATE "${TEMPLATE}"`);

Object.assign(process.env, {
  NODE_ENV: 'test',
  LOG_LEVEL: process.env.LOG_LEVEL ?? 'error',
  DATABASE_URL: urlFor(database),
  JWT_ACCESS_SECRET: 'test-only-signing-key-0123456789abcdef',
  UPLOAD_DIR: uploads,
  MAX_UPLOAD_MB: '2',
  RATE_LIMIT_PER_MINUTE: '100000',
  ENABLE_API_DOCS: 'true',
});

afterAll(async () => {
  const { db } = await import('../../src/db.ts');
  await db.$disconnect();
  rmSync(uploads, { recursive: true, force: true });
});
