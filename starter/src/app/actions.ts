"use server";

import { refresh } from "next/cache";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";
import { auth } from "@/lib/auth";
import { createParty, deleteParty, PartyDateTakenError } from "@/lib/parties";
import { parsePartyForm } from "@/lib/party-input";
import { requireUser } from "@/lib/session";

export type CreatePartyState = {
  fieldErrors?: Partial<Record<string, string[]>>;
};

export async function createPartyAction(
  _prev: CreatePartyState,
  formData: FormData,
): Promise<CreatePartyState> {
  await requireUser();
  const parsed = parsePartyForm(formData);
  if (!parsed.success) {
    return { fieldErrors: z.flattenError(parsed.error).fieldErrors };
  }
  try {
    await createParty(parsed.data);
  } catch (error) {
    if (error instanceof PartyDateTakenError) {
      return { fieldErrors: { date: [error.message] } };
    }
    throw error;
  }
  refresh();
  return {};
}

export async function deletePartyAction(id: number) {
  await requireUser();
  await deleteParty(id);
  refresh();
}

export async function signOutAction() {
  await auth.api.signOut({ headers: await headers() });
  redirect("/login");
}
