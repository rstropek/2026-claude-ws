import { defineConfig } from "vitest/config";
import { testDatabaseUrl } from "./test/db.ts";

export default defineConfig({
  resolve: { tsconfigPaths: true },
  test: {
    projects: [
      {
        extends: true,
        test: {
          name: "unit",
          include: ["src/**/*.test.ts"],
          exclude: ["src/**/*.int.test.ts"],
        },
      },
      {
        extends: true,
        test: {
          // Talks to a real Postgres DB; src/db picks up the test DB via DATABASE_URL.
          name: "integration",
          include: ["src/**/*.int.test.ts"],
          globalSetup: ["./test/vitest-global-setup.ts"],
          env: { DATABASE_URL: integrationDatabaseUrl() },
          fileParallelism: false,
        },
      },
    ],
  },
});

function integrationDatabaseUrl(): string {
  try {
    return testDatabaseUrl("test");
  } catch {
    return ""; // Unit tests must run without a DB; globalSetup reports the missing DATABASE_URL.
  }
}
