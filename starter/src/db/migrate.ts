import { migrate } from "drizzle-orm/node-postgres/migrator";
import { db } from "./index";

// Applies pending migrations from ./drizzle (created by `npm run db:generate`).
export async function runMigrations() {
  await migrate(db, { migrationsFolder: "./drizzle" });
}
