# Demo: Watching Claude Code's API traffic with mitmproxy

[`claude-via-mitmproxy.sh`](claude-via-mitmproxy.sh) runs a single Claude Code prompt
(`claude -p`) through a throwaway [mitmproxy](https://mitmproxy.org) instance (`mitmweb`).
You can then see in the browser exactly what Claude Code sends to the Anthropic API: the
system prompt, the tool definitions, the messages, the model, the headers and the streamed
response.

Each run is self-contained:

- mitmweb listens on `127.0.0.1:18080` (proxy) and `127.0.0.1:18081` (web UI) only.
- mitmproxy generates a **new CA for every run** in a temporary directory. Only the Claude
  process trusts it (`NODE_EXTRA_CA_CERTS`); nothing is installed system-wide. The directory,
  including the CA's private key, is deleted when the script exits.
- The web UI is protected by a **random token per run**, which the script prints as part of the URL.
- Claude runs with `--safe-mode` (no user/project customizations) and `--no-session-persistence`.

## On the workshop VMs

Everything is preinstalled by `infra/cloud-init.yaml`:

- mitmproxy standalone binaries (`mitmproxy`, `mitmdump`, `mitmweb` in `/usr/local/bin`)
- the script as `/usr/local/bin/claude-via-mitmproxy.sh` (on the `PATH`)
- a Caddy site `https://<host>:8081` that forwards to the mitmweb UI with the VM's
  Let's Encrypt certificate. NSG port 8081 is open.

### 1. Log in to Claude Code once

Claude Code is installed **without credentials** on the VMs. Without a login the script stops
with `Not logged in · Please run /login`. Log in once per VM:

```bash
claude auth login            # Claude subscription; --console for an API (Console) account
claude auth status           # "loggedIn": true
```

`claude auth login` prints a URL. Open it in your local browser, sign in and paste the code shown
back into the terminal. Alternatively, `export ANTHROPIC_API_KEY=sk-ant-...` in the shell you
run the script from.

### 2. Run the demo

```bash
claude-via-mitmproxy.sh "What is 2+2? Answer with one word."
```

Expected output:

```text
mitmproxy web UI: https://<host>:8081/?token=<random>
Running Claude model haiku with prompt "What is 2+2? Answer with one word." ...

Four

Claude exited with status 0.
Inspect the flows at https://<host>:8081/?token=<random>, then press Enter to clean up.
```

### 3. Inspect the traffic

Open the printed URL (including `?token=...`) in your browser **before pressing Enter**. mitmweb
and its flows disappear when the script exits.

Things worth showing (observed with Claude Code 2.1.337, subscription login, model `haiku`):

- `POST https://api.anthropic.com/v1/messages?beta=true`, the actual model call:
  - **Request** tab: JSON body with `model` (`claude-haiku-5-5`), `stream: true`, `max_tokens`,
    `system` (several blocks of Claude Code's system prompt), `tools` (the built-in tool definitions
    such as `Bash`, `Read`, `Edit`, `Write`, `Agent`, `Skill`, `ToolSearch`) and `messages`. Your
    prompt is the last text block of the user message, after `<system-reminder>` blocks that Claude
    Code adds automatically. A further message carries the environment info (working directory,
    OS, deferred tools, available agents and skills, today's date).
  - **Request headers**: `anthropic-version`, `anthropic-beta`, `User-Agent: claude-cli/...`,
    `X-Claude-Code-Session-Id`, the `X-Stainless-*` SDK headers, and `Authorization: Bearer ...`
    (subscription login) or `x-api-key` (API key).
  - **Response** tab: the server-sent event stream (`message_start`, `content_block_start`,
    `content_block_delta`, `content_block_stop`, `message_delta`, `message_stop`, `ping`) including
    token usage.
- The requests around the model call, all on `api.anthropic.com` unless noted: `/api/claude_cli/bootstrap`,
  `/api/oauth/account/settings`, `/api/organizations/<org id>/model_selector/cc`, `/api/directory/server-urls`,
  feature-flag style calls, `/api/event_logging/v2/batch` (telemetry) and a log upload to
  `http-intake.logs.*.datadoghq.com`. Which ones appear depends on the Claude Code version and login type.

> **Before projecting the web UI:** the flows contain personal data of the logged-in account: the
> `Authorization` header (a live access token), the **account's email address** inside the
> `/v1/messages` request body (in a `<system-reminder>` block) and the organization ID in URLs.
> Use a demo account, or scroll past these parts and don't show the request headers.

Press Enter in the terminal to stop mitmweb and delete the temporary CA. Ctrl+C or closing the
terminal/SSH session cleans up as well.

### Options

| Variable | Default | Purpose |
|---|---|---|
| `CLAUDE_MITM_MODEL` | `haiku` | Model alias or ID passed to `claude --model` |
| `MITM_PROXY_PORT` | `18080` | Local proxy port |
| `MITM_WEB_PORT` | `18081` | Local web UI port (Caddy on the VMs forwards `:8081` to `18081`, so don't change it there) |
| `MITM_PUBLIC_URL` | `https://<host>:8081` on the VMs (from `/opt/workshop/fqdn`), otherwise `http://127.0.0.1:18081` | URL printed for the web UI |

## On your own machine

Install mitmproxy natively (standalone binaries from <https://mitmproxy.org>, `brew install mitmproxy`
or `uv tool install mitmproxy`) so that `mitmweb` is on the `PATH`, log in to Claude Code, then:

```bash
./demos/mitmproxy/claude-via-mitmproxy.sh "Hi"
```

The UI URL is then `http://127.0.0.1:18081/?token=...`.

## Quick checks without logging in

These checks work on a fresh VM without Claude credentials:

```bash
# 1. Binaries and script are installed
mitmweb --version
command -v claude-via-mitmproxy.sh

# 2. The script starts mitmweb and prints the UI URL. Without a login, Claude itself
#    fails with "Not logged in · Please run /login". Open the URL before pressing Enter:
#    the server-urls / event_logging requests are already visible, decrypted.
claude-via-mitmproxy.sh "Hi"
```

From your laptop, `https://<host>:8081/` returns `502` while no script is running (certificate ok,
nothing listening on 18081) and `403` without a valid token while it is running. Both are expected.

## Troubleshooting

- **`Port 18080 is already in use`**: another run is still active (e.g. in a second terminal or
  tmux window). Finish it, or use other ports via `MITM_PROXY_PORT` / `MITM_WEB_PORT` (on the VMs,
  the UI is then only reachable through an SSH tunnel, because Caddy forwards to 18081).
- **`claude: command not found`** in a non-interactive SSH command (`ssh dev@host 'claude-via-mitmproxy.sh'`):
  `~/.local/bin` is only on the `PATH` of login/interactive shells. Use `ssh -t dev@host bash -lc '...'`
  or just log in interactively.
- **Browser shows `403`**: open the URL including `?token=...` exactly as printed.
  Each run has a new token.
- **Claude reports TLS / certificate errors**: make sure no global `NODE_EXTRA_CA_CERTS` or proxy
  settings in `~/.claude/settings.json` override the script's environment.
