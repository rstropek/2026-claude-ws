import { auth } from "./auth";

// The one login of the app, from DEMO_USER_EMAIL / DEMO_USER_PASSWORD (.env; pre-filled on the
// workshop VMs). The password is synced on every server start so it can be changed in .env.
export async function ensureDemoUser() {
  const email = process.env.DEMO_USER_EMAIL;
  const password = process.env.DEMO_USER_PASSWORD;
  if (!email || !password) {
    throw new Error(
      "DEMO_USER_EMAIL and DEMO_USER_PASSWORD must be set (see .env.example)",
    );
  }

  const ctx = await auth.$context;
  const hash = await ctx.password.hash(password);
  const existing = await ctx.internalAdapter.findUserByEmail(email);
  if (existing) {
    await ctx.internalAdapter.updatePassword(existing.user.id, hash);
    return;
  }
  const user = await ctx.internalAdapter.createUser(
    { email, name: "Workshop", emailVerified: true },
    { method: "admin" },
  );
  await ctx.internalAdapter.linkAccount({
    userId: user.id,
    providerId: "credential",
    accountId: user.id,
    password: hash,
  });
}
