// hello: the entry-point question from step 2, asked through query() instead of
// `claude -p`. query() spawns the Claude Code binary that ships with the SDK and
// reads the same stream-json events that `claude -p --output-format stream-json`
// prints.
import { readFileSync } from "node:fs";
import { query } from "@anthropic-ai/claude-agent-sdk";
import { baseOptions, drain, printResult, printToolCalls } from "./shared.ts";

type Entrypoint = {
  kind: string;
  name: string;
  file: string;
  line: number;
  checksSession: boolean;
  data: string[];
};

export async function hello(): Promise<void> {
  // The same JSON Schema file the claude -p step uses.
  const schema = JSON.parse(
    readFileSync(
      new URL("../../headless/entrypoints.schema.json", import.meta.url),
      "utf8",
    ),
  );

  console.log(
    `This process is ${process.pid}. In a second terminal: pgrep -laP ${process.pid}`,
  );

  const messages = query({
    prompt:
      "List every page, Server Action and route handler of this app. For each one: its file and line, whether it validates the session with requireUser() before it touches data, and which tables it reads or writes.",
    options: {
      ...baseOptions(),
      tools: ["Read", "Grep", "Glob"],
      outputFormat: { type: "json_schema", schema },
      persistSession: false,
    },
  });

  const result = await drain(messages, (message) => {
    // Every event by type, to show it is the stream-json protocol.
    const subtype = "subtype" in message ? `/${message.subtype}` : "";
    console.log(`[${message.type}${subtype}]`);
    if (message.type === "system" && message.subtype === "init") {
      console.log(
        `   Claude Code ${message.claude_code_version}, model ${message.model}, apiKeySource ${message.apiKeySource}, ${message.skills.length} skills, ${message.mcp_servers.length} MCP servers, ${message.tools.length} tools`,
      );
    }
    printToolCalls(message);
  });

  printResult(result);
  if (result.subtype !== "success") process.exit(1);

  const { entrypoints } = result.structured_output as {
    entrypoints: Entrypoint[];
  };
  console.table(
    entrypoints.map((e) => ({
      kind: e.kind,
      name: e.name,
      where: `${e.file}:${e.line}`,
      session: e.checksSession ? "yes" : "NO",
      data: e.data.join(", "),
    })),
  );
}
