// Test database helpers, shared by Vitest and Playwright.
// Each suite gets its own DB next to the dev DB: <db>_test (Vitest), <db>_e2e (Playwright).
// CLI (used by playwright.config.ts): `node test/db.ts recreate` recreates $DATABASE_URL's DB.
import pg from "pg";

export function testDatabaseUrl(suffix: string): string {
  try {
    process.loadEnvFile();
  } catch {
    // No .env file: DATABASE_URL must come from the environment.
  }
  const base = process.env.DATABASE_URL;
  if (!base) throw new Error("DATABASE_URL is not set (see .env.example)");
  const url = new URL(base);
  url.pathname = `${url.pathname}_${suffix}`;
  return url.toString();
}

export async function recreateDatabase(databaseUrl: string): Promise<void> {
  const url = new URL(databaseUrl);
  const name = url.pathname.slice(1);
  url.pathname = "/postgres";
  const client = new pg.Client({ connectionString: url.toString() });
  await client.connect();
  try {
    await client.query(`DROP DATABASE IF EXISTS "${name}" WITH (FORCE)`);
    await client.query(`CREATE DATABASE "${name}"`);
  } finally {
    await client.end();
  }
}

if (import.meta.main && process.argv[2] === "recreate") {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("DATABASE_URL is not set");
  await recreateDatabase(url);
}
