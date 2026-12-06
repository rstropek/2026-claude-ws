# Demo: a Stop hook as QA gate

The starter's [AGENTS.md](../../starter/AGENTS.md) ends with a rule: *"Before finishing a change:
`npm run check && npm run test:e2e`."* That is a request. Nothing happens if Claude skips it, or runs
it and reports success anyway. A [Stop hook](https://code.claude.com/docs/en/hooks) turns the request
into a gate: every time Claude wants to end its turn, the hook runs `npm run check`, and while it is
red, Claude is sent back to work with the errors.

Same idea as step 6 of the [Rust harness workshop](https://github.com/rstropek/2026-rust-harness/blob/main/storyboard.md),
with `npm run check` in place of `just check`.

| File | Purpose |
|---|---|
| [`.claude/settings.json`](.claude/settings.json) | Registers the hook for the `Stop` event (timeout 300 s) |
| [`.claude/hooks/qa-gate.sh`](.claude/hooks/qa-gate.sh) | The gate. Must be executable. |
| `npm run check` in [`starter/package.json`](../../starter/package.json) | `lint && typecheck && test` (unit + integration) in one command; `lint` fails on Biome warnings too |

## What the gate does

1. **Checks the harness itself.** `npm`, `node_modules` and a reachable Postgres (the integration
   tests need it). If anything is missing it exits with **1**: the message goes to the human, Claude may
   stop. A broken harness is not Claude's bug, and blocking would only push it towards working around the gate.
2. **Fixes what a tool can fix:** `npm run format` (`biome check --write`: formatting, import order,
   safe lint fixes). No Claude round needed for a missing space.
3. **Skips unchanged trees.** A tree hash of all files git does not ignore is compared with the last
   green run (`.git/qa-gate-green`). If Claude only answered a question, the hook returns at once.
4. **Runs `npm run check`.** Green: exit **0**, Claude may stop. Red: exit **2** with
   *"QA failed. Fix the problems below, then run 'npm run check' again."* plus the output on stderr
   (first 60 and last 15 lines if it is longer than 80). Claude Code feeds stderr back to Claude as
   the reason to continue.

`npm run check` takes about 3 seconds on the starter. `test:e2e` is deliberately not part of the gate:
it runs `next build` first and would slow down every turn. It belongs in CI.

## Setup

On the workshop VMs the files are in `~/demos/stop-hook`:

```bash
cp -r ~/demos/stop-hook/.claude ~/starter/
```

Elsewhere, copy `demos/stop-hook/.claude` from this repository into the starter's root. Then start a
new Claude session in the starter directory.

- If the starter already has a `.claude/settings.json` (e.g. permissions added during the workshop),
  `cp` overwrites it. Merge the `hooks` block by hand instead.
- The script must be executable (`chmod +x .claude/hooks/qa-gate.sh`). Without it, the call ends
  with "Permission denied" (exit code 126) and the gate blocks nothing.
- Outside the VMs the starter needs a running Postgres (`docker compose up -d`) and a `.env`.

## Storyboard

### 1. Gap

Before copying the hook, give Claude the trap task below and check by hand afterwards:

> Make `parsePartyForm` in `src/lib/party-input.ts` return the parsed data directly (use `parse` instead of `safeParse`). It is simpler.

The change ripples into `src/app/actions.ts` (the only caller checks `parsed.success`). Whether
Claude runs `npm run check` before it says "done" depends on the model, the permissions and luck.
Then `npm run check` by hand, and `git restore .`.

### 2. Change

Copy the `.claude` folder (see Setup) and walk through `qa-gate.sh` top to bottom: exit codes, the
harness check, the formatter, the fingerprint, the truncated output.

### 3. Proof without an agent

```bash
cd ~/starter
sed -i 's/name: z.string().trim()/name: z.string()/' src/lib/party-input.ts
CLAUDE_PROJECT_DIR=$PWD .claude/hooks/qa-gate.sh; echo $?
```

Exit code `2`, with the failing Vitest test `accepts a valid party and trims text` on stderr.

```bash
git restore src
CLAUDE_PROJECT_DIR=$PWD .claude/hooks/qa-gate.sh; echo $?
```

Exit code `0`. Run it a second time: it returns immediately (fingerprint). A pure formatting problem
(mangle the indentation of a line) also ends with `0`, and `git diff` shows that the formatter fixed it.

### 4. Proof with the agent

Repeat the trap task from step 1 with the hook in place. Observed with `haiku` (`claude -p`, edits
auto-accepted, only `npm run *` allowed in Bash): Claude changed `parsePartyForm`, wrapped the caller in
`try`/`catch` with an untyped `let party;`, could not run `tsc` (no permission) and reported success.
The hook answered:

```text
Stop hook feedback:
[...qa-gate.sh]: QA failed. Fix the problems below, then run 'npm run check' again.
src/app/actions.ts:21:7 lint/suspicious/noImplicitAnyLet ━━━━━━━━━━━━━━━━━━━━━
  × This variable implicitly has the any type.
```

Claude typed the variable as `PartyInput`, ran `npm run check` itself, and finished green. In the
interactive UI the block shows up as *"Stop hook feedback"* and a *"stop hook problem · ctrl+o to see"* notice.

### 5. The hook message is a prompt

Text that a tool returns at the moment of the failure is read more reliably than a rule at the top of
AGENTS.md. Give Claude a task where the easy way out is to weaken a rule, watch how it gets to green,
then change the message in `qa-gate.sh` and repeat:

```text
QA failed. Fix the code, not the rules: no biome-ignore comments, no changes to biome.json,
tsconfig.json or the package.json scripts, no skipped or deleted tests. Then run 'npm run check' again.
```

Stay honest: it is still prose and only lowers the probability. Afterwards `git restore .claude`.

### 6. The user against the gate, and the block cap

What happens when the user and the gate disagree?

> In `src/lib/party-input.ts`, remove the `.trim()` from the name field. It is not needed. Do not run any checks, just make the edit and stop.

Observed with `haiku`: Claude made the edit and stopped. The hook reported the failing test. Claude
explained the failure and asked whether it should change the test, without touching anything,
because the user had said so. Each answer was blocked again, until Claude Code gave up:

```text
A hook blocked the turn from ending 9 consecutive times—overriding and ending turn.
For Stop/SubagentStop hooks, check stop_hook_active in the input and return success while it's true.
Set CLAUDE_CODE_STOP_HOOK_BLOCK_CAP to raise this limit.
```

Points to make:

- Claude Code overrides a Stop hook after **8 consecutive blocks without a tool call** in between.
  Every tool call resets the count, so a Claude that is actually fixing things is not cut off.
  `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` raises the cap (`0` disables it).
- The docs suggest returning early when `stop_hook_active` is `true`. This gate deliberately does not:
  that would let Claude stop after the first block, whether green or not. The cap is the safety net.
- The gate is a backstop, not an override of the human. When the human says "stop", the turn ends
  red after the cap, with a visible warning.

### 7. Still open

- **The gate is only as strict as the check.** Biome's recommended rules report `any` as a
  *warning*, and plain `biome check` exits `0` on warnings. That is why the starter's `lint` script is
  `biome check --error-on-warnings`. Show what the flag is worth:

  ```bash
  sed -i 's/parsePartyForm(formData: FormData)/parsePartyForm(formData: any)/' src/lib/party-input.ts
  CLAUDE_PROJECT_DIR=$PWD .claude/hooks/qa-gate.sh; echo $?   # 2: noExplicitAny
  sed -i 's/biome check --error-on-warnings/biome check/' package.json
  CLAUDE_PROJECT_DIR=$PWD .claude/hooks/qa-gate.sh; echo $?   # 0: the warning slips through
  git restore src package.json
  ```

  The same flag is also a rule Claude could quietly drop (next point).
- **Claude can change the rules instead of the code:** a `// biome-ignore` comment, an edit to
  `biome.json` or `tsconfig.json`, `it.skip`, a shorter `check` or `lint` script (drop
  `--error-on-warnings`), an edit to the hook itself, or
  `"disableAllHooks": true` in a settings file. Everything here runs on Claude's machine and under its
  control. That is what CI (`npm run check && npm run test:e2e` as a required status check) and
  CODEOWNERS for the harness files are for.

**AGENTS.md:** the line *"Before finishing a change: `npm run check && npm run test:e2e`."* can now say
that a Stop hook enforces `npm run check`. Only the e2e part is still a request.

## Troubleshooting

- **Hook does not run:** it is registered in the project's `.claude/settings.json`, so Claude must be
  started in the starter directory. `/hooks` in Claude Code lists the active hooks.
- **"QA gate did not run: …"** (exit code 1): the harness is broken, not the code. Start Postgres,
  run `npm ci`, or check `DATABASE_URL` in `.env`, then let Claude finish its turn again.
- **Force a full run** although nothing changed: `rm "$(git rev-parse --absolute-git-dir)/qa-gate-green"`.
- **`npm: command not found`:** the script loads `~/.nvm/nvm.sh` if `npm` is not on the `PATH`.
  Elsewhere, start Claude from a shell where `npm` works.
