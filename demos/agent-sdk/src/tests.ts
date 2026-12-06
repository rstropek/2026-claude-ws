// tests: test run and analysis. The agent runs the suite through run_tests, reads
// the code and the tests, and answers in a shape a zod schema fixes, so the
// program gets typed data instead of prose.
import { query } from "@anthropic-ai/claude-agent-sdk";
import { z } from "zod";
import { maintainerServer, RUN_TESTS } from "./run-tests.ts";
import {
  baseOptions,
  drain,
  jsonSchema,
  printModelUsage,
  printResult,
} from "./shared.ts";

const TestReport = z.object({
  suite: z.object({
    passed: z.number().int(),
    failed: z.number().int(),
  }),
  areas: z.array(
    z.object({
      file: z
        .string()
        .describe(
          "Repo-relative source file under src/lib or src/app that holds domain logic, data access or Server Actions",
        ),
      testFiles: z
        .array(z.string())
        .describe("Repo-relative test files that exercise this file"),
      untested: z
        .array(z.string())
        .describe(
          "Behavior of this file that no test pins, one short sentence each, at most three",
        ),
    }),
  ),
});

export async function tests(): Promise<void> {
  const messages = query({
    prompt:
      "Run the whole test suite with run_tests. Then map the tests to the source files under src/lib and src/app that hold domain logic, data access or Server Actions. For each file, name the test files that exercise it and at most three behaviors that no test pins, such as a session check or a business rule.",
    options: {
      ...baseOptions(),
      // Built-in tools: read-only. No Bash, so run_tests is the only way to run anything.
      tools: ["Read", "Grep", "Glob"],
      mcpServers: { maintainer: maintainerServer() },
      allowedTools: ["Read", "Grep", "Glob", RUN_TESTS],
      permissionMode: "dontAsk",
      outputFormat: { type: "json_schema", schema: jsonSchema(TestReport) },
      persistSession: false,
    },
  });

  const result = await drain(messages);
  printResult(result);
  printModelUsage(result.modelUsage);
  if (result.subtype !== "success") process.exit(1);

  // Parse again on this side: the schema is the contract, and zod gives types.
  const report = TestReport.parse(result.structured_output);
  console.log(
    `\nSuite: ${report.suite.passed} passed, ${report.suite.failed} failed\n`,
  );
  for (const area of report.areas) {
    console.log(`${area.file}  (${area.testFiles.join(", ") || "no tests"})`);
    for (const gap of area.untested) console.log(`   - ${gap}`);
  }
}
