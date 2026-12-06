import { asc, eq } from "drizzle-orm";
import { db } from "@/db";
import { type Party, parties } from "@/db/schema";
import type { PartyInput } from "./party-input";

export class PartyDateTakenError extends Error {
  constructor(public readonly date: string) {
    super(`There is already a party on ${date}`);
    this.name = "PartyDateTakenError";
  }
}

export function listParties(): Promise<Party[]> {
  return db
    .select()
    .from(parties)
    .orderBy(asc(parties.date), asc(parties.time));
}

export async function createParty(input: PartyInput): Promise<Party> {
  try {
    const [party] = await db.insert(parties).values(input).returning();
    if (!party) throw new Error("Insert returned no row");
    return party;
  } catch (error) {
    if (isUniqueViolation(error, "parties_date_unique")) {
      throw new PartyDateTakenError(input.date);
    }
    throw error;
  }
}

export async function deleteParty(id: number): Promise<void> {
  await db.delete(parties).where(eq(parties.id, id));
}

// Drizzle wraps driver errors in DrizzleQueryError; the pg error is in `cause`.
function isUniqueViolation(error: unknown, constraint: string): boolean {
  const pgError = error instanceof Error && error.cause ? error.cause : error;
  return (
    typeof pgError === "object" &&
    pgError !== null &&
    "code" in pgError &&
    pgError.code === "23505" &&
    "constraint" in pgError &&
    pgError.constraint === constraint
  );
}
