import { execFileSync } from 'node:child_process';
import pg from 'pg';
import { runSql, serverUrl, TEMPLATE, urlFor } from './databases.ts';

async function dropTestDatabases(): Promise<void> {
  const client = new pg.Client({ connectionString: serverUrl });
  await client.connect();
  const { rows } = await client.query<{ datname: string }>(
    "SELECT datname FROM pg_database WHERE datname LIKE 'rallytrack\\_test\\_%'",
  );
  for (const { datname } of rows) await client.query(`DROP DATABASE IF EXISTS "${datname}" WITH (FORCE)`);
  await client.end();
}

export default async function setup() {
  await dropTestDatabases();
  await runSql(`CREATE DATABASE "${TEMPLATE}"`);
  // The real migrations, so the tests also prove that they work.
  execFileSync('node_modules/.bin/prisma', ['migrate', 'deploy'], {
    env: { ...process.env, DATABASE_URL: urlFor(TEMPLATE) },
    stdio: 'pipe',
  });
  return dropTestDatabases;
}
