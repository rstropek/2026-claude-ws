# Workshop VMs

Creates one Ubuntu 24.04 VM per participant (+1 trainer VM `vm-claude-00`) in `rg-claude-workshop`.

| File | Purpose |
|---|---|
| `config.sh` | Defaults (RG, region `swedencentral`, `Standard_D2s_v5`, user `dev`, 12 participants, demo user email, starter repo/branch). Each can be overridden via env var. |
| `main.bicep` | VNet + NSG (ports 22, 80, 443, 8443, 8081, 8080, 18888, 5432) + N VMs via AVM `avm/res/compute/virtual-machine`, each with a public IP + DNS name. |
| `cloud-init.yaml` | Installs dev tools, PostgreSQL, GitHub CLI, Node.js LTS (nvm), Claude Code, Python 3 + uv, Playwright Chromium, mitmproxy, code-server + Caddy, and copies the starter project to `~/starter` incl. a per-VM `.env`. |
| `deploy.sh` | Quota check, create RG, generate secrets, roll out the deployment stack (with retry), write credentials. |
| `verify.sh` | Checks per VM: cloud-init finished, tool versions, Postgres, services, `~/starter` (.env, deps, DB migrations), `~/demos`, ports, HTTPS certificate. |
| `destroy.sh` | Deletes all resources in the RG (the RG itself is kept, empty). |

## Workflow

```bash
az login                      # pick the right subscription: az account set -s <id>
cd infra
./deploy.sh                   # 12 participants -> 13 VMs; -n <count> for a different number, -y to skip the prompt
./verify.sh                   # waits until cloud-init has finished (~8-10 min after deployment)
```

Files in `infra/credentials/` (git-ignored, `chmod 600`):

- `credentials-<ts>.md` / `.csv`: SSH user/password, host, PG password to hand out (German handout; the CSV also contains each VM's demo app login)
- `params-<ts>.json`: all deployment parameters incl. secrets (for repairs, see below)

VMs where Azure botches OS provisioning (`OSProvisioningInternalError`, happened 2 out of 13 times in testing)
are deleted automatically by `deploy.sh` and recreated with the same secrets (max. 2 retries).

### Rebuild a single VM (e.g. a participant broke it)

```bash
az vm delete -g rg-claude-workshop -n vm-claude-07 --yes
./deploy.sh -r credentials/params-<ts>.json -y      # same credentials as before
```

## On every VM

- **Starter project** in `~/starter`: the `starter/` folder of `STARTER_REPO` (`config.sh`, default
  `https://github.com/rstropek/2026-claude-ws`, branch `main`) as its own git repo with one initial commit,
  `npm ci` done, DB migrated. The repo must be public and is cloned when the VM boots, so push starter changes before deploying.
  `~/starter/.env` (chmod 600) holds `DATABASE_URL`, `DEMO_USER_EMAIL` (same everywhere), `DEMO_USER_PASSWORD` and
  `BETTER_AUTH_SECRET` (both random per VM). Attendees find their demo app login there:
  `cd ~/starter && npm run dev` → `https://<host>:8443`.
  These values are deliberately *not* exported globally (e.g. `/etc/environment`), because Next.js gives real env vars precedence over `.env`.
- Node.js LTS via nvm, Claude Code (`claude`), GitHub CLI (`gh`), all without auth
- Python 3 (Ubuntu 24.04 system Python 3.12; `python`, `pip`, `venv`) and `uv`/`uvx` in `~/.local/bin`. System pip refuses global installs (PEP 668): use `uv` or a venv.
- Playwright Chromium + system libraries (`PLAYWRIGHT_VERSION` in `cloud-init.yaml`, matching `@playwright/test` in the starter). On version drift: `npx playwright install chromium` (no sudo).
- PostgreSQL, reachable from the internet: `postgres://dev:<PG password>@<host>:5432/dev` (superuser role `dev`, own random password per VM). On the VM, `psql` works without a password (`~/.pgpass`).
- code-server (VS Code in the browser incl. terminal) at `https://<host>`, as a fallback in case SSH is blocked by corporate networks. Password = SSH password.
- Demo apps with a valid certificate: app on `localhost:3000` (Next.js default) → `https://<host>:8443`. Plain HTTP via 80/8080/18888 still works.
- **mitmproxy demo:** mitmproxy standalone binaries (`MITMPROXY_VERSION` in `cloud-init.yaml`) and
  [`demos/mitmproxy/claude-via-mitmproxy.sh`](../demos/mitmproxy/README.md) as `/usr/local/bin/claude-via-mitmproxy.sh`
  (embedded into customData by `main.bicep`, so local changes are deployed without pushing).
  Its mitmweb UI is published at `https://<host>:8081` (Caddy → `127.0.0.1:18081`, random token per run).
  Requires a Claude Code login on the VM first.
- **Stop hook demo:** the repo's `demos/` folder is copied to `~/demos` (from the same clone as the starter,
  so push before deploying). Attendees copy [`demos/stop-hook/.claude`](../demos/stop-hook/README.md) into `~/starter`.
- **Headless storybook:** [`storybook.md`](../storybook.md) uses `~/demos/headless` (schemas, jq filter, review rubric) and
  `~/demos/agent-sdk` (Agent SDK program, `npm ci` done during setup). Requires a Claude Code login on the VM first.
- Caddy obtains a Let's Encrypt certificate for 443/8443/8081 (TLS-ALPN via 443 only, so port 80 stays free for apps).
- PostgreSQL, code-server and Caddy start automatically on boot.
- build-essential, git, vim, curl, jq, ripgrep, tmux, …
- Setup log: `/var/log/workshop-setup.log`; boot diagnostics/serial console enabled in the portal.

## Notes

- **Secrets in customData:** PG, code-server and demo app secrets are passed via cloud-init `customData` and are therefore visible to anyone who can read the RG's deployment history. Acceptable for the training scenario.
- **Let's Encrypt:** Hostnames are stable per RG (`claude-NN-<hash>`). LE allows max. 5 certificates per identical hostname per week. So don't do a full redeploy more than ~4× per week, otherwise the certificate is missing (code-server is then only reachable via SSH tunnel).
- Port 80 can only be bound by root (e.g. `sudo`); 8080 and 18888 work without.

After the workshop:

```bash
./destroy.sh
```
