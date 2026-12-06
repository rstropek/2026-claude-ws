import { beforeEach, describe, expect, it } from "vitest";
import { db } from "@/db";
import { parties } from "@/db/schema";
import {
  createParty,
  deleteParty,
  listParties,
  PartyDateTakenError,
} from "./parties";

const party = {
  name: "Christmas party",
  description: "Bring cookies",
  location: "Bei Udo",
  date: "2026-12-24",
  time: "18:30",
};

describe("parties", () => {
  beforeEach(async () => {
    await db.delete(parties);
  });

  it("creates and lists parties ordered by date", async () => {
    await createParty({ ...party, name: "New Year", date: "2026-12-31" });
    await createParty(party);

    const result = await listParties();

    expect(result.map((p) => p.name)).toEqual(["Christmas party", "New Year"]);
    expect(result[0]?.time).toBe("18:30:00");
  });

  it("allows only one party per day", async () => {
    await createParty(party);

    await expect(
      createParty({ ...party, name: "Second party" }),
    ).rejects.toBeInstanceOf(PartyDateTakenError);
  });

  it("deletes a party", async () => {
    const created = await createParty(party);

    await deleteParty(created.id);

    expect(await listParties()).toEqual([]);
  });
});
