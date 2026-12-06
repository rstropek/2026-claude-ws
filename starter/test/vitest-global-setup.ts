import { drizzle } from "drizzle-orm/node-postgres";
import { migrate } from "drizzle-orm/node-postgres/migrator";
import { recreateDatabase, testDatabaseUrl } from "./db.ts";

// Integration tests: fresh <db>_test database with all migrations applied.
export default async function setup() {
  const url = testDatabaseUrl("test");
  await recreateDatabase(url);
  const db = drizzle(url);
  await migrate(db, { migrationsFolder: "./drizzle" });
  await db.$client.end();
}
