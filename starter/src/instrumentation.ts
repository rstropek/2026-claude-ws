// Runs once per server start, before requests are handled.
export async function register() {
  // `next build` also loads this file; only touch the DB when actually serving on Node.js.
  if (
    process.env.NEXT_RUNTIME !== "nodejs" ||
    process.env.NEXT_PHASE === "phase-production-build"
  ) {
    return;
  }
  const { runMigrations } = await import("./db/migrate");
  await runMigrations();
  const { ensureDemoUser } = await import("./lib/demo-user");
  await ensureDemoUser();
}
