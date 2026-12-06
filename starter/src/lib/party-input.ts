import { z } from "zod";

// Validation for user input (form data). Kept free of DB imports so it is unit-testable.
export const partyInputSchema = z.object({
  name: z.string().trim().min(1, "Name is required").max(100),
  description: z.string().trim().max(1000).default(""),
  location: z.string().trim().min(1, "Location is required").max(200),
  date: z.iso.date("Date must be YYYY-MM-DD"),
  time: z.iso.time({ precision: -1, error: "Time must be HH:MM" }),
});

export type PartyInput = z.infer<typeof partyInputSchema>;

export function parsePartyForm(formData: FormData) {
  return partyInputSchema.safeParse({
    name: formData.get("name") ?? "",
    description: formData.get("description") ?? "",
    location: formData.get("location") ?? "",
    date: formData.get("date") ?? "",
    time: formData.get("time") ?? "",
  });
}
