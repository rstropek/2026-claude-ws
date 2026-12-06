import { betterAuth } from "better-auth";
import { drizzleAdapter } from "better-auth/adapters/drizzle";
import { nextCookies } from "better-auth/next-js";
import { db } from "@/db";
import * as schema from "@/db/schema";

// Login protects the internet-facing demo app from strangers, not attendees from each other:
// there is exactly one shared demo user (see src/lib/demo-user.ts), no sign-up.
// All auth calls run server-side (Server Actions, requireUser), so there is no /api/auth route
// and no baseURL; the "Base URL is not set" warning at startup is expected.
export const auth = betterAuth({
  database: drizzleAdapter(db, { provider: "pg", schema }),
  emailAndPassword: { enabled: true, disableSignUp: true },
  plugins: [nextCookies()], // must stay last
});
