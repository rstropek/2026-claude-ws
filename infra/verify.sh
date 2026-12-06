#!/usr/bin/env bash
# Checks every VM in $RESOURCE_GROUP: SSH port reachable, cloud-init finished,
# tool versions (node, npm, claude, gh, psql, git, python, uv, mitmweb), services, ~/starter (.env, deps, DB), ports, HTTPS.
# Waits for cloud-init to finish if it is still running.
#
#   ./verify.sh
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh

VMS=$(az vm list -g "$RESOURCE_GROUP" --query "[].name" -o tsv | sort)
[[ -z "$VMS" ]] && { echo "No VMs in $RESOURCE_GROUP"; exit 1; }

# Executed as root via run-command. The user-level checks go into a temp script
# that runs as the admin user (avoids sudo -i quoting issues).
read -r -d '' REMOTE <<'EOF' || true
U="__ADMIN_USER__"
cloud-init status --wait >/dev/null 2>&1 || true
echo "cloud-init: $(cloud-init status | tail -1)"
if [ -f /opt/workshop/READY ]; then echo "READY: yes"; else echo "READY: NO (see /var/log/workshop-setup.log)"; fi
cat >/tmp/ws-check.sh <<'INNER'
cd "$HOME"; export NVM_DIR="$HOME/.nvm"; . "$NVM_DIR/nvm.sh" >/dev/null 2>&1
export PATH="$HOME/.local/bin:$PATH"
echo "node:   $(node -v 2>&1)"
echo "npm:    $(npm -v 2>&1)"
echo "claude: $(claude --version 2>&1)"
echo "gh:     $(gh --version 2>&1 | head -1)"
echo "psql:   $(psql --version 2>&1)"
echo "git:    $(git --version 2>&1)"
echo "python: $(python --version 2>&1), venv: $(python3 -c 'import venv, ensurepip' 2>/dev/null && echo ok || echo MISSING)"
echo "uv:     $(uv --version 2>&1)"
echo "pg:     $(psql -h localhost -tAc 'select 1' 2>&1 | head -1) (1 = ok, via ~/.pgpass)"
echo "code-server: $(code-server --version 2>&1 | head -1)"
echo "mitmweb: $(mitmweb --version 2>&1 | head -1), demo script: $(command -v claude-via-mitmproxy.sh || echo MISSING)"
echo "playwright chromium: $(ls -d "$HOME"/.cache/ms-playwright/chromium-* 2>/dev/null | xargs -r -n1 basename | tr '\n' ' ' || true)"
if cd "$HOME/starter" 2>/dev/null; then
  echo "starter: commits=$(git rev-list --count HEAD 2>&1) node_modules=$([ -d node_modules ] && echo yes || echo NO) .env=$(stat -c %a .env 2>/dev/null || echo MISSING)"
  echo "starter .env keys: $(grep -oE '^[A-Z_]+=' .env 2>/dev/null | tr -d '=' | tr '\n' ' ')"
  echo "starter db migrations: $(psql -h localhost -tAc 'select count(*) from drizzle.__drizzle_migrations' 2>&1 | head -1)"
  echo "stop hook demo: $([ -x "$HOME/demos/stop-hook/.claude/hooks/qa-gate.sh" ] && echo yes || echo MISSING)"
  echo "agent sdk demo: $([ -d "$HOME/demos/agent-sdk/node_modules/@anthropic-ai/claude-agent-sdk" ] && echo yes || echo MISSING)"
else
  echo "starter: MISSING"
fi
INNER
chmod 755 /tmp/ws-check.sh
cd /tmp && sudo -u "$U" -H bash /tmp/ws-check.sh
rm -f /tmp/ws-check.sh
echo "services: postgresql=$(systemctl is-enabled postgresql)/$(systemctl is-active postgresql) code-server=$(systemctl is-active code-server@$U) caddy=$(systemctl is-active caddy)"
echo "demo env vars NOT global (else they override .env): $(grep -qE '^(DEMO_USER|BETTER_AUTH)' /etc/environment && echo NO || echo yes)"
echo "port 80 free for apps: $(ss -ltn 'sport = :80' | tail -n +2 | grep -q . && echo NO || echo yes)"
EOF
REMOTE="${REMOTE//__ADMIN_USER__/$ADMIN_USER}"

OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
for vm in $VMS; do
  (
    fqdn=$(az network public-ip show -g "$RESOURCE_GROUP" -n "$vm-pip" --query dnsSettings.fqdn -o tsv 2>/dev/null || true)
    {
      echo "=== $vm ($fqdn)"
      az vm run-command invoke -g "$RESOURCE_GROUP" -n "$vm" --command-id RunShellScript \
        --scripts "$REMOTE" --query "value[0].message" -o tsv 2>&1 \
        | sed -e '/^Enable succeeded/d' -e '/^\[stdout\]/d' -e '/^\[stderr\]/d' -e '/^$/d' -e 's/^/  /'
      for p in 22 5432; do
        if timeout 5 bash -c "</dev/tcp/$fqdn/$p" 2>/dev/null; then echo "  port $p: open"; else echo "  port $p: NOT reachable"; fi
      done
      # code-server via Caddy with a publicly trusted certificate (no -k!)
      echo "  code-server https: $(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "https://$fqdn/healthz" || true) (200 = ok, 000 = TLS/connection failed)"
      echo "  app https :8443: $(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "https://$fqdn:8443/" || true) (502 = cert ok but no app on :3000 yet, 000 = TLS/connection failed)"
      echo "  mitmweb https :8081: $(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "https://$fqdn:8081/" || true) (502 = cert ok, no claude-via-mitmproxy.sh running, 000 = TLS/connection failed)"
    } >"$OUT/$vm.txt"
  ) &
done
wait
cat "$OUT"/*.txt

echo
NOT_READY=$(grep -L "READY: yes" "$OUT"/*.txt | xargs -r -n1 basename | sed 's/\.txt$//')
if [[ -n "$NOT_READY" ]]; then
  echo "NOT ready: $NOT_READY"; exit 1
fi
echo "All $(wc -w <<<"$VMS") VMs ready."
