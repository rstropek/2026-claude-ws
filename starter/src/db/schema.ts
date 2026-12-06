import {
  date,
  integer,
  pgTable,
  text,
  time,
  timestamp,
} from "drizzle-orm/pg-core";

// Dates and times are plain local values (no time zones): date "YYYY-MM-DD", time "HH:MM:SS".
export const parties = pgTable("parties", {
  id: integer().primaryKey().generatedAlwaysAsIdentity(),
  name: text().notNull(),
  description: text().notNull().default(""),
  // Free text such as "Bei Udo"; intentionally not structured.
  location: text().notNull(),
  // Business rule: at most one party per day. Enforced by this unique constraint;
  // src/lib/parties.ts maps violations to PartyDateTakenError.
  date: date({ mode: "string" }).notNull().unique("parties_date_unique"),
  time: time().notNull(),
  createdAt: timestamp("created_at").notNull().defaultNow(),
});

export type Party = typeof parties.$inferSelect;
export type NewParty = typeof parties.$inferInsert;

// better-auth tables (user, session, account, verification)
export * from "./auth-schema";
