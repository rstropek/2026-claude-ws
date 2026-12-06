import { describe, expect, it } from "vitest";
import { partyInputSchema } from "./party-input";

const valid = {
  name: "Christmas party",
  description: "",
  location: "Bei Udo",
  date: "2026-12-24",
  time: "18:30",
};

describe("partyInputSchema", () => {
  it("accepts a valid party and trims text", () => {
    const result = partyInputSchema.parse({
      ...valid,
      name: "  Christmas party  ",
    });
    expect(result.name).toBe("Christmas party");
  });

  it.each([
    ["name", ""],
    ["location", "   "],
    ["date", "24.12.2026"],
    ["date", "2026-02-30"],
    ["time", "25:00"],
  ])("rejects invalid %s %j", (field, value) => {
    const result = partyInputSchema.safeParse({ ...valid, [field]: value });
    expect(result.success).toBe(false);
  });
});
