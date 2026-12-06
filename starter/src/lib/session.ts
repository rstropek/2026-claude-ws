import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { auth } from "./auth";

// Call at the start of every page component and Server Action that needs a logged-in user.
// src/proxy.ts only does an optimistic cookie check; this validates the session.
export async function requireUser() {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) redirect("/login");
  return session.user;
}
