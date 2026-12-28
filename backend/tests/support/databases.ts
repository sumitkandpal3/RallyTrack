import pg from 'pg';

export const TEMPLATE = 'rallytrack_test_template';

/** Needs a throwaway PostgreSQL server; see the README. Never point this at real data. */
export const serverUrl =
  process.env.TEST_DATABASE_URL ?? 'postgresql://test:test@127.0.0.1:55432/test';

export function urlFor(database: string): string {
  const url = new URL(serverUrl);
  url.pathname = `/${database}`;
  return url.toString();
}

export async function runSql(...statements: string[]): Promise<void> {
  const client = new pg.Client({ connectionString: serverUrl });
  await client.connect();
  try {
    for (const statement of statements) await client.query(statement);
  } finally {
    await client.end();
  }
}
