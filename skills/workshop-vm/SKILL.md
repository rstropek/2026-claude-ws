---
name: workshop-vm
description: How the Claude Code workshop VMs work - connecting via SSH or code-server in the browser, logging in to Claude Code on the VM, tmux, installed tools (Node/nvm, Python/uv, PostgreSQL, Playwright, gh, mitmproxy), open ports and URLs, the starter project, demos and per-VM secrets. Use this skill whenever a workshop participant asks how to connect to or work on their workshop VM, has SSH or login trouble, wants to run or open the starter app, asks about ports, URLs, passwords, the database or what is installed - and whenever you are running on a workshop VM yourself (/opt/workshop/READY exists), even if the user just says "my VM", "the workshop machine" or "the server".
---

# Workshop VM

Every participant of the Claude Code workshop gets their own Ubuntu 24.04 VM in Azure. It is a
trusted, throwaway environment (`sudo` works; everything is deleted after the workshop), so
participants can experiment freely.

## Where am I?

This skill is read by agents in two places. Check first:

```bash
test -f /opt/workshop/READY && echo "on the workshop VM"
```

- **On the VM** (file exists): you are most likely helping with the code in `~/starter`. Read
  the shared sections and [On the VM](#on-the-vm). Skip *From the laptop*.
- **Not on the VM**: you are on the participant's own machine (Windows, macOS or Linux) and
  your job is getting them onto their VM. Read the shared sections and
  [From the laptop](#from-the-laptop).

## Credentials and secrets

**The handout.** Host name, SSH user, SSH password and PostgreSQL password are handed out
individually by the workshop leader. They differ per VM. Never guess or invent them; on the
laptop, ask the participant to look them up in their handout. Use these placeholders:

| Placeholder | Meaning |
|---|---|
| `<host>` | Full DNS name of the VM |
| `<user>` | SSH user (usually `dev`) |
| `<ssh-password>` | SSH password, also the code-server password |
| `<pg-password>` | PostgreSQL password |

**`~/starter/.env` on the VM** is generated per VM and holds `DATABASE_URL` (including the
PostgreSQL password), `DEMO_USER_EMAIL` / `DEMO_USER_PASSWORD` (the starter app login) and
`BETTER_AUTH_SECRET`. On the VM, read values from there instead of asking. Keep it out of git
(it is ignored), out of code, docs and memory, and don't export its values globally (e.g. in
`~/.bashrc` or `/etc/environment`): Next.js gives real environment variables precedence over
`.env`, so that would silently override the file.

Don't write real passwords anywhere persistent (files, commits, Claude memory). They only live
as long as the workshop, but they still give access to the participant's VM.

## What's on the VM

Only the setup-specific details; the tools themselves behave as usual.

- **Node.js** LTS via nvm. nvm is loaded by `~/.bashrc`, so non-interactive shells and scripts
  need `. ~/.nvm/nvm.sh` first.
- **Claude Code** and **uv/uvx** in `~/.local/bin` (added to `PATH` in `~/.bashrc`).
- **Python** 3.12 (system). Global `pip install` is refused (PEP 668), so use `uv` or a venv.
- **PostgreSQL**: superuser role and database named `<user>`. On the VM, `psql` needs no password
  (`~/.pgpass`). It is reachable from outside too:
  `postgres://<user>:<pg-password>@<host>:5432/<user>`.
- **Playwright** Chromium with system libraries, matching the starter's `@playwright/test`. On a
  version mismatch: `npx playwright install chromium` (no sudo).
- **GitHub CLI** (`gh`), not logged in.
- **mitmproxy** binaries and `claude-via-mitmproxy.sh` for the API traffic demo.
- **code-server** (VS Code in the browser) and **Caddy** (Let's Encrypt certificate, HTTPS proxy).
  PostgreSQL, code-server and Caddy start on boot.
- Usual CLI tools: git, vim, nano, jq, ripgrep, `fdfind` (Ubuntu's name for fd), tree, htop,
  tmux, build-essential.

## Starter project and demos

The starter code comes from the workshop repository https://github.com/rstropek/2026-claude-ws
(folder `starter/`). On the VM it lives in **`~/starter`**, set up as its own git repo with one
initial commit, dependencies installed, database migrated and `.env` written.
`npm run dev` serves the app on `localhost:3000`, published as `https://<host>:8443`. The login
is in `.env`. `~/starter/AGENTS.md` is the source of truth for stack, conventions and project
commands; read it before working on the code.

`~/demos` holds the workshop demos, each with a README: `stop-hook` (QA gate hook to copy into
`~/starter/.claude`), `mitmproxy` (inspect Claude Code's API traffic), `headless` and
`agent-sdk` (Claude non-interactively and via the Agent SDK). The mitmproxy, headless and
Agent SDK demos need a Claude Code login on the VM.

## Open ports

Only these inbound ports are reachable from the internet. Everything else (e.g. 3000 or 5173
directly) is blocked, so use the HTTPS proxy, a free HTTP port, or SSH port forwarding.

| Port | Use |
|---|---|
| 22 | SSH |
| 443 | `https://<host>`: code-server |
| 8443 | `https://<host>:8443`: HTTPS proxy to `localhost:3000` |
| 8081 | `https://<host>:8081`: mitmweb UI of the mitmproxy demo |
| 8080, 18888 | Plain HTTP for other apps, no sudo needed |
| 80 | Plain HTTP, binding needs `sudo` |
| 5432 | PostgreSQL |

Apps on 8080, 18888 or 80 must listen on `0.0.0.0` to be reachable. Port 3000 doesn't need that,
because Caddy proxies to it locally.

## tmux

tmux is recommended for anything long-running, including Claude Code itself. When the SSH
connection drops (Wi-Fi, laptop sleep, VPN), every process started in it dies, and a Claude
session dies with it. Inside tmux it keeps running on the VM and the participant just reattaches.
Suggest one session named `claude` (`tmux new -A -s claude` creates it or reattaches), so
everyone in the room uses the same commands. Many participants don't know tmux: when it comes
up, give them just the few commands they need (create/attach, list, detach, a second window).
A Claude session lost outside tmux can be resumed with `claude --continue` or `claude --resume`.

## On the VM

- **Don't ask for the host name.** It is in `/opt/workshop/fqdn`, so give the participant real
  URLs, e.g. `https://$(cat /opt/workshop/fqdn):8443`. `<user>` is `whoami`. Database and app
  secrets are in `~/starter/.env`. Nothing on the VM side needs the handout.
- **You are a guest in the participant's session.** You are probably running inside their tmux
  session, and whatever listens on port 3000 is most likely their own `npm run dev`. Don't kill
  tmux sessions or processes you didn't start. Run servers you need in the background (and stop
  them when done), or ask the participant to start them in a second tmux window.
- **Troubleshooting:**
  - `https://<host>:8443` returns 502: nothing listens on port 3000 yet.
  - Setup incomplete right after the VM was created: setup takes ~10 minutes and is done when
    `/opt/workshop/READY` exists. The log is `/var/log/workshop-setup.log`.
  - Service down: `sudo systemctl status caddy` / `code-server@<user>` / `postgresql`.
  - VM broken beyond repair: the workshop leader can rebuild it with the same credentials. Local
    changes are lost, so push anything valuable to a git remote first.

## From the laptop

- **Hand the participant the commands; don't run `ssh` yourself.** Password login needs an
  interactive terminal, which your shell doesn't have. Connection: `ssh <user>@<host>`, then the
  password, and `yes` to the host fingerprint on first connect.
- **Match the participant's OS.** `ssh` is built into Windows (PowerShell), macOS and Linux.
  If they want password-free logins (which also lets you run non-interactive
  `ssh <user>@<host> '<command>'` checks for them), help set up a key with `ssh-keygen`, then
  `ssh-copy-id <user>@<host>` on macOS/Linux. Windows has no `ssh-copy-id`; append the public key
  to `~/.ssh/authorized_keys` on the VM instead.
- **SSH blocked (common on corporate networks):** the fallback is `https://<host>` in the browser,
  which is code-server with an integrated terminal. The password is `<ssh-password>`. Everything
  else works the same from that terminal.
- **Optional:** VS Code with *Remote - SSH*, or `ssh -L <port>:localhost:<port> <user>@<host>` to
  reach a VM port that isn't open publicly.
- **Claude login on the VM:** Claude Code is installed there but not logged in. Once connected,
  the participant runs `claude` (ideally in `~/starter` inside tmux) and logs in. The VM has no
  browser, so they copy the login URL into the laptop's browser and paste the code shown there
  back into the terminal.
