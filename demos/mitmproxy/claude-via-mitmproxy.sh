#!/usr/bin/env bash
# Runs one Claude Code print-mode prompt through an ephemeral, natively installed
# mitmproxy (mitmweb) so you can inspect the API traffic in the browser.
# See README.md next to this script.

set -Eeuo pipefail

usage() {
  cat <<'EOF'
Usage: claude-via-mitmproxy.sh [PROMPT]

Runs one Claude Code print-mode prompt through an ephemeral mitmweb instance.
PROMPT defaults to "Hi".

Optional environment variables:
  CLAUDE_MITM_MODEL  Claude model alias (default: haiku)
  MITM_PROXY_PORT    Local proxy port (default: 18080)
  MITM_WEB_PORT      Local web UI port (default: 18081)
  MITM_PUBLIC_URL    URL under which the web UI is reachable from your browser.
                     Default on workshop VMs: https://<vm host>:8081 (Caddy),
                     otherwise http://127.0.0.1:<MITM_WEB_PORT>.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi
if (( $# > 1 )); then
  usage >&2
  exit 64
fi

for required_command in claude mitmweb curl; do
  if ! command -v "$required_command" >/dev/null 2>&1; then
    printf 'Required command not found: %s\n' "$required_command" >&2
    exit 127
  fi
done

readonly prompt="${1:-Hi}"
readonly model="${CLAUDE_MITM_MODEL:-haiku}"
readonly proxy_port="${MITM_PROXY_PORT:-18080}"
readonly web_port="${MITM_WEB_PORT:-18081}"
readonly proxy_url="http://127.0.0.1:${proxy_port}"

if [[ -n "${MITM_PUBLIC_URL:-}" ]]; then
  web_url="${MITM_PUBLIC_URL%/}"
elif [[ -s /opt/workshop/fqdn ]]; then
  # Workshop VM: Caddy terminates TLS on :8081 and forwards to 127.0.0.1:18081.
  web_url="https://$(< /opt/workshop/fqdn):8081"
else
  web_url="http://127.0.0.1:${web_port}"
fi
readonly web_url

# Fresh config dir per run: mitmproxy generates a new CA (incl. private key) here,
# and everything is deleted again on exit.
readonly temporary_directory="$(mktemp -d "${TMPDIR:-/tmp}/claude-mitmproxy.XXXXXX")"
readonly ca_file="${temporary_directory}/mitmproxy-ca-cert.pem"
readonly log_file="${temporary_directory}/mitmweb.log"
# Random token protecting the web UI (it may be reachable from the internet via Caddy).
readonly web_token="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"

mitmweb_pid=''

cleanup() {
  local exit_code=$?

  # Ignore further signals so cleanup always completes: closing a terminal/SSH
  # session typically delivers SIGHUP twice (terminal hangup + tmux/sshd).
  trap - EXIT
  trap '' HUP INT TERM
  if [[ -n "$mitmweb_pid" ]]; then
    kill "$mitmweb_pid" 2>/dev/null || true
    wait "$mitmweb_pid" 2>/dev/null || true
  fi
  rm -rf "$temporary_directory"
  exit "$exit_code"
}

trap cleanup EXIT
trap 'exit 129' HUP   # e.g. SSH connection or terminal closed while waiting for Enter
trap 'exit 130' INT
trap 'exit 143' TERM

port_in_use() { (: <"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }
for port in "$proxy_port" "$web_port"; do
  if port_in_use "$port"; then
    printf 'Port %s is already in use. Is another claude-via-mitmproxy.sh still running\n' "$port" >&2
    printf '(other terminal, tmux window)? Finish it first, or see MITM_PROXY_PORT/MITM_WEB_PORT.\n' >&2
    exit 1
  fi
done

# Both listeners bind to 127.0.0.1 only. On workshop VMs, the web UI is published
# by Caddy with a valid TLS certificate; the proxy itself is never exposed.
mitmweb \
  --listen-host 127.0.0.1 \
  --listen-port "$proxy_port" \
  --web-host 127.0.0.1 \
  --web-port "$web_port" \
  --no-web-open-browser \
  --set confdir="$temporary_directory" \
  --set web_password="$web_token" \
  >"$log_file" 2>&1 &
mitmweb_pid=$!

ready=false
for _ in {1..150}; do
  if ! kill -0 "$mitmweb_pid" 2>/dev/null; then
    break
  fi
  if [[ -s "$ca_file" ]] \
    && curl -s -o /dev/null --max-time 1 "http://127.0.0.1:${web_port}/" \
    && port_in_use "$proxy_port"; then
    ready=true
    break
  fi
  sleep 0.1
done

if [[ "$ready" != true ]]; then
  printf 'mitmweb did not become ready. Output:\n' >&2
  cat "$log_file" >&2 || true
  exit 1
fi

printf 'mitmproxy web UI: %s/?token=%s\n' "$web_url" "$web_token"
printf 'Running Claude model %s with prompt "%s" ...\n\n' "$model" "$prompt"

set +e
env \
  HTTP_PROXY="$proxy_url" \
  HTTPS_PROXY="$proxy_url" \
  NO_PROXY='localhost,127.0.0.1,::1' \
  http_proxy="$proxy_url" \
  https_proxy="$proxy_url" \
  no_proxy='localhost,127.0.0.1,::1' \
  NODE_EXTRA_CA_CERTS="$ca_file" \
  DISABLE_AUTOUPDATER=1 \
  claude \
    --safe-mode \
    --no-session-persistence \
    --model "$model" \
    -p \
    -- "$prompt"
claude_status=$?
set -e

printf '\nClaude exited with status %d.\n' "$claude_status"
if [[ -t 0 ]]; then
  printf 'Inspect the flows at %s/?token=%s, then press Enter to clean up. ' "$web_url" "$web_token"
  read -r _ || true
else
  printf 'Standard input is not a terminal; cleaning up immediately.\n'
fi

exit "$claude_status"
