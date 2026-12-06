// Helpers every subcommand shares: which repository, which model, how the event
// stream is printed, and the environment the Claude Code subprocess gets.
import { relative } from "node:path";
import type {
  ModelUsage,
  SDKMessage,
  SDKResultMessage,
} from "@anthropic-ai/claude-agent-sdk";
import { z } from "zod";

// The program lives in ~/demos/agent-sdk and works on the directory it is started
// from (~/starter). Every query() runs there, so the spawned Claude Code loads the
// starter's AGENTS.md like the TUI does. PARTY_REPO overrides it.
export const repoRoot = process.env.PARTY_REPO ?? process.cwd();

// MAINTAINER_MODEL overrides the model, e.g. claude-haiku-5-5 for a cheaper run.
export const model = process.env.MAINTAINER_MODEL ?? "claude-opus-5-5";

// Options every query() shares. options.env replaces the subprocess environment
// instead of adding to it, so start from process.env, or PATH and the login are
// gone. strictMcpConfig loads only the MCP servers this program passes, so the
// user's claude.ai connectors stay out.
export function baseOptions() {
  return {
    cwd: repoRoot,
    model,
    env: { ...process.env },
    strictMcpConfig: true,
  };
}

function short(value: unknown): string {
  const text = typeof value === "string" ? value : JSON.stringify(value);
  const rel = text.startsWith(repoRoot) ? relative(repoRoot, text) : text;
  return rel.replace(/\s+/g, " ").slice(0, 100);
}

// One line per tool call, the same view as ~/demos/headless/tool-calls.jq on
// `claude -p --output-format stream-json`.
export function printToolCalls(message: SDKMessage): void {
  if (message.type !== "assistant") return;
  const indent = message.parent_tool_use_id ? "    " : "";
  for (const block of message.message.content) {
    if (block.type !== "tool_use") continue;
    const input = block.input as Record<string, unknown>;
    const arg =
      input.file_path ??
      input.pattern ??
      input.command ??
      input.description ??
      input;
    console.log(`${indent}-> ${block.name} ${short(arg)}`);
  }
}

export function formatUsd(value: number): string {
  return `${value.toFixed(3)} USD`;
}

export function printResult(result: SDKResultMessage): void {
  console.log(
    `== ${result.num_turns} turns, ${(result.duration_ms / 1000).toFixed(1)} s, ${formatUsd(result.total_cost_usd)}, ${result.subtype}`,
  );
}

export function printModelUsage(usage: Record<string, ModelUsage>): void {
  for (const [name, u] of Object.entries(usage)) {
    const tokens =
      u.inputTokens +
      u.outputTokens +
      u.cacheReadInputTokens +
      u.cacheCreationInputTokens;
    console.log(
      `   ${name.padEnd(28)} ${String(tokens).padStart(9)} tokens  ${formatUsd(u.costUSD)}`,
    );
  }
}

// query() throws after yielding an error result. This returns the result either
// way, so callers can print cost and denials before they exit.
export async function drain(
  messages: AsyncIterable<SDKMessage>,
  onMessage: (message: SDKMessage) => void = printToolCalls,
): Promise<SDKResultMessage> {
  let result: SDKResultMessage | undefined;
  try {
    for await (const message of messages) {
      onMessage(message);
      if (message.type === "result") result = message;
    }
  } catch (error) {
    if (!result) throw error;
  }
  if (!result) throw new Error("The agent ended without a result message.");
  return result;
}

// outputFormat wants a JSON Schema. zod 4 writes one, but its default "$schema"
// is draft 2020-12, which the CLI's validator rejects ("no schema with key or
// ref"). Draft 7 passes.
export function jsonSchema(type: z.ZodType): Record<string, unknown> {
  return z.toJSONSchema(type, { target: "draft-7" }) as Record<string, unknown>;
}
