#!/usr/bin/env bash
# Stop hook: Claude may only finish its turn when `npm run check` is green.
# Docs: https://code.claude.com/docs/en/hooks
#
# Exit codes: 0 = Claude may stop
#             2 = blocked; stderr goes back to Claude as the reason to keep working
#             1 = the gate itself is broken; stderr goes to the human, Claude may stop
cd "$CLAUDE_PROJECT_DIR" || exit 1

# On the workshop VMs Node.js comes from nvm. Load it if Claude was started without it.
if ! command -v npm >/dev/null && [ -s "$HOME/.nvm/nvm.sh" ]; then
  . "$HOME/.nvm/nvm.sh" >/dev/null
fi

# A broken harness is not Claude's bug. Claude cannot repair it, and blocking would
# only push it towards working around the gate. Tell the human instead.
broken() {
  echo "QA gate did not run: $1 The code is unchecked." >&2
  exit 1
}
command -v npm >/dev/null || broken "'npm' is not installed."
[ -d node_modules ] || broken "node_modules is missing, run 'npm ci'."
# The integration tests need Postgres (DATABASE_URL from .env or the environment).
db_error=$(node -e '
  try { process.loadEnvFile(); } catch {}
  if (!process.env.DATABASE_URL) { console.log("DATABASE_URL is not set."); process.exit(1); }
  const c = new (require("pg").Client)({ connectionString: process.env.DATABASE_URL, connectionTimeoutMillis: 3000 });
  c.connect().then(() => c.end(), (e) => { console.log(`Postgres is not reachable (${e.message}).`); process.exit(1); });
' 2>&1) || broken "$db_error"

export NO_COLOR=1 # Claude reads the output; ANSI codes are noise.

# What a tool can fix deterministically, the tool fixes: no Claude round needed.
# (`biome check --write`: formatting, import order, safe lint fixes.)
npm run --silent format >/dev/null 2>&1

# Nothing changed since the last green run (Claude only answered a question)?
# Then there is nothing to check. The fingerprint is a tree hash of all files that
# git does not ignore, so a commit in between does not hide a change.
green="$(git rev-parse --absolute-git-dir 2>/dev/null)/qa-gate-green"
tree=$(export GIT_INDEX_FILE="$green.index" && git add --all 2>/dev/null && git write-tree 2>/dev/null)
if [ -n "$tree" ] && [ "$tree" = "$(cat "$green" 2>/dev/null)" ]; then
  exit 0
fi

if ! output=$(npm run --silent check 2>&1); then
  echo "QA failed. Fix the problems below, then run 'npm run check' again." >&2
  # The first error is usually the cause and the later ones follow from it, so show
  # the top. The last lines hold the summary of the step that failed.
  lines=$(wc -l <<<"$output")
  if [ "$lines" -le 80 ]; then
    echo "$output" >&2
  else
    {
      head -n 60 <<<"$output"
      echo "… $((lines - 75)) lines left out; run 'npm run check' to see all of them …"
      tail -n 15 <<<"$output"
    } >&2
  fi
  exit 2
fi

if [ -n "$tree" ]; then
  echo "$tree" >"$green"
fi
