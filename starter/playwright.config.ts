import { defineConfig, devices } from "@playwright/test";
import { testDatabaseUrl } from "./test/db.ts";

// E2E runs a production build on its own port against a fresh <db>_e2e database,
// so it does not interfere with `npm run dev` on port 3000.
const port = 3100;
export const e2eUser = { email: "e2e@example.com", password: "e2e-password" };
// ??=: Playwright loads this config again in every worker.
process.env.E2E_DATABASE_URL ??= testDatabaseUrl("e2e");

export default defineConfig({
  testDir: "./e2e",
  fullyParallel: false,
  workers: 1,
  forbidOnly: !!process.env.CI,
  reporter: "list",
  use: {
    baseURL: `http://localhost:${port}`,
    trace: "on-first-retry",
  },
  projects: [{ name: "chromium", use: { ...devices["Desktop Chrome"] } }],
  webServer: {
    command: `node test/db.ts recreate && next build && next start -p ${port}`,
    url: `http://localhost:${port}`,
    reuseExistingServer: false,
    env: {
      DATABASE_URL: process.env.E2E_DATABASE_URL,
      DEMO_USER_EMAIL: e2eUser.email,
      DEMO_USER_PASSWORD: e2eUser.password,
      BETTER_AUTH_SECRET: "e2e-only-secret-not-used-anywhere-else",
    },
    timeout: 180_000,
  },
});
