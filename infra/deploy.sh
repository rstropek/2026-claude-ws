#!/usr/bin/env bash
# Creates the workshop VMs (participants + 1 trainer VM) in $RESOURCE_GROUP.
#
#   ./deploy.sh                 # 12 participants -> 13 VMs
#   ./deploy.sh -n 5            # 5 participants  -> 6 VMs
#   ./deploy.sh -n 12 -y        # no confirmation prompt
#   ./deploy.sh -r credentials/params-<ts>.json
#                               # repair/re-run with the SAME secrets, e.g. after deleting a
#                               # broken VM with `az vm delete -g rg-claude-workshop -n vm-claude-07 --yes`
#
# Options: -n <participants>  -l <location>  -s <vm size>  -r <params file>  -y (yes)
# Further overrides via env vars, see config.sh.
#
# Result (git-ignored, chmod 600):
#   credentials/credentials-<ts>.{csv,md}  SSH/PG credentials to hand out (CSV also has the demo-app logins)
#   credentials/params-<ts>.json           deployment parameters incl. all secrets (needed for -r)
#
# VMs that fail OS provisioning (rare transient Azure error) are deleted and re-created
# automatically (up to 2 retries) with the same secrets.
# A fresh run (without -r) generates new secrets; customData cannot change on existing VMs,
# so run destroy.sh first if VMs from an earlier run still exist.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh

ASSUME_YES=false
REUSE_PARAMS=""
while getopts "n:l:s:r:yh" opt; do
  case $opt in
    n) PARTICIPANTS="$OPTARG" ;;
    l) LOCATION="$OPTARG" ;;
    s) VM_SIZE="$OPTARG" ;;
    r) REUSE_PARAMS="$OPTARG" ;;
    y) ASSUME_YES=true ;;
    *) sed -n '2,22p' "$0"; exit 1 ;;
  esac
done

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

command -v az >/dev/null || die "Azure CLI (az) not found"
command -v jq >/dev/null || die "jq not found"
command -v openssl >/dev/null || die "openssl not found"

if [[ -n "$REUSE_PARAMS" ]]; then
  [[ -f "$REUSE_PARAMS" ]] || die "Params file $REUSE_PARAMS not found"
  P() { jq -r ".parameters.$1.value" "$REUSE_PARAMS"; }
  VM_COUNT=$(P vmCount); LOCATION=$(P location); NAME_PREFIX=$(P namePrefix)
  VM_SIZE=$(P vmSize); ADMIN_USER=$(P adminUsername); DEMO_USER_EMAIL=$(P demoUserEmail)
  STARTER_REPO=$(P starterRepoUrl); STARTER_REF=$(P starterRef)
  PARTICIPANTS=$((VM_COUNT - 1))
else
  VM_COUNT=$((PARTICIPANTS + 1))
fi

log "Azure context"
az account show --query "{subscription:name, id:id, user:user.name}" -o table \
  || die "Not logged in. Run: az login"

# ---------------------------------------------------------------- quota check
log "Checking SKU availability and quota for $VM_COUNT x $VM_SIZE in $LOCATION"
SKU_JSON=$(az vm list-skus -l "$LOCATION" --size "$VM_SIZE" --resource-type virtualMachines -o json \
  --query "[?name=='$VM_SIZE'] | [0].{family:family, vcpus: capabilities[?name=='vCPUs'].value | [0], restrictions: length(restrictions)}")
[[ "$SKU_JSON" == "null" || -z "$SKU_JSON" ]] && die "VM size $VM_SIZE not offered in $LOCATION"
[[ $(jq -r .restrictions <<<"$SKU_JSON") != "0" ]] && die "VM size $VM_SIZE is restricted for this subscription in $LOCATION"
FAMILY=$(jq -r .family <<<"$SKU_JSON")
VCPUS=$(jq -r .vcpus <<<"$SKU_JSON")

# VMs/IPs that already exist in the RG don't need additional quota
EXISTING_VMS=0
if [[ $(az group exists -n "$RESOURCE_GROUP") == "true" ]]; then
  EXISTING_VMS=$(az vm list -g "$RESOURCE_GROUP" --query "length(@)" -o tsv)
fi
NEW_VMS=$((VM_COUNT > EXISTING_VMS ? VM_COUNT - EXISTING_VMS : 0))
NEEDED=$((NEW_VMS * VCPUS))

check_quota() { # name-value  needed  label  json
  local cur lim
  cur=$(jq -r --arg n "$1" '.[] | select(.name.value==$n) | .currentValue' <<<"$4")
  lim=$(jq -r --arg n "$1" '.[] | select(.name.value==$n) | .limit' <<<"$4")
  [[ -z "$cur" ]] && die "Quota '$1' not found"
  printf '  %-40s used %4s / limit %4s, need +%s\n' "$3" "$cur" "$lim" "$2"
  (( cur + $2 <= lim )) || die "Not enough quota for $3. Request an increase in the portal (Quotas) or choose another size/region."
}
VM_USAGE=$(az vm list-usage -l "$LOCATION" -o json)
NET_USAGE=$(az network list-usages -l "$LOCATION" -o json)
check_quota cores "$NEEDED" "Total regional vCPUs" "$VM_USAGE"
check_quota "$FAMILY" "$NEEDED" "$FAMILY vCPUs" "$VM_USAGE"
check_quota PublicIPAddresses "$NEW_VMS" "Public IP addresses" "$NET_USAGE"
check_quota IPv4StandardSkuPublicIpAddresses "$NEW_VMS" "Standard IPv4 public IPs" "$NET_USAGE"

echo
echo "  Resource group : $RESOURCE_GROUP ($LOCATION)"
TN_RANGE=$( ((PARTICIPANTS > 0)) && printf ', 01..%02d = participants' "$PARTICIPANTS" || true)
echo "  VMs            : $VM_COUNT (vm-$NAME_PREFIX-00 = trainer$TN_RANGE), $EXISTING_VMS already exist"
echo "  Size           : $VM_SIZE ($VCPUS vCPUs each)"
echo "  Admin user     : $ADMIN_USER"
echo "  Starter        : $STARTER_REPO ($STARTER_REF) -> ~/starter"
echo "  Secrets        : ${REUSE_PARAMS:-newly generated}"
if ! $ASSUME_YES; then
  read -r -p "Proceed? [y/N] " a; [[ "$a" =~ ^[yY]$ ]] || exit 1
fi

# Anonymous check (no local credentials): the VMs clone without auth, so the repo must be public
GIT_TERMINAL_PROMPT=0 git -c credential.helper= ls-remote --exit-code "$STARTER_REPO" "$STARTER_REF" >/dev/null 2>&1 \
  || die "Starter repo $STARTER_REPO (ref $STARTER_REF) is not publicly reachable"

# ---------------------------------------------------------------- resource group
if [[ $(az group exists -n "$RESOURCE_GROUP") == "false" ]]; then
  log "Creating resource group $RESOURCE_GROUP"
  az group create -n "$RESOURCE_GROUP" -l "$LOCATION" -o none
fi

# ---------------------------------------------------------------- secrets / params file
mkdir -p credentials
chmod 700 credentials
TS=$(date +%Y%m%d-%H%M%S)
if [[ -n "$REUSE_PARAMS" ]]; then
  PARAM_FILE="$REUSE_PARAMS"
else
  # Random string from a charset. '|| true' masks tr's SIGPIPE (exit 141) once head
  # has enough bytes; with pipefail + set -e that would otherwise abort the script.
  randstr() { { LC_ALL=C tr -dc "$1" </dev/urandom || true; } | head -c "$2"; }
  # Readable but compliant (upper, lower, digit, special): e.g. KXPmqrt-4827
  gen_pw() {
    echo "$(randstr 'ABCDEFGHJKLMNPQRSTUVWXYZ' 3)$(randstr 'abcdefghijkmnpqrstuvwxyz' 4)-$(randstr '23456789' 4)"
  }
  SSH_PW=(); PG_PW=(); DEMO_PW=(); AUTH_SECRETS=()
  for ((i = 0; i < VM_COUNT; i++)); do
    SSH_PW+=("$(gen_pw)")
    PG_PW+=("$(gen_pw)")
    DEMO_PW+=("$(randstr 'A-HJ-NP-Za-km-z2-9' 16)")   # starter app login, in ~/starter/.env
    AUTH_SECRETS+=("$(openssl rand -base64 32)")
  done
  toarr() { printf '%s\n' "$@" | jq -R . | jq -s .; }

  PARAM_FILE="credentials/params-$TS.json"
  (umask 077; jq -n \
    --argjson vmCount "$VM_COUNT" \
    --arg location "$LOCATION" \
    --arg namePrefix "$NAME_PREFIX" \
    --arg vmSize "$VM_SIZE" \
    --arg adminUsername "$ADMIN_USER" \
    --arg demoUserEmail "$DEMO_USER_EMAIL" \
    --arg starterRepoUrl "$STARTER_REPO" \
    --arg starterRef "$STARTER_REF" \
    --argjson demoPw "$(toarr "${DEMO_PW[@]}")" \
    --argjson sshPw "$(toarr "${SSH_PW[@]}")" \
    --argjson pgPw "$(toarr "${PG_PW[@]}")" \
    --argjson authSecrets "$(toarr "${AUTH_SECRETS[@]}")" \
    '{
      "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
      contentVersion: "1.0.0.0",
      parameters: {
        vmCount: {value: $vmCount},
        location: {value: $location},
        namePrefix: {value: $namePrefix},
        vmSize: {value: $vmSize},
        adminUsername: {value: $adminUsername},
        demoUserEmail: {value: $demoUserEmail},
        starterRepoUrl: {value: $starterRepoUrl},
        starterRef: {value: $starterRef},
        adminPasswords: {value: {values: $sshPw}},
        pgPasswords: {value: {values: $pgPw}},
        appSecrets: {value: {demoUserPasswords: $demoPw, betterAuthSecrets: $authSecrets}}
      }
    }' >"$PARAM_FILE")
fi

# ---------------------------------------------------------------- deploy (with retry)
deploy_stack() {
  az stack group create \
    --name "$STACK_NAME" \
    --resource-group "$RESOURCE_GROUP" \
    --template-file main.bicep \
    --parameters "@$PARAM_FILE" \
    --action-on-unmanage deleteAll \
    --deny-settings-mode none \
    --description "Claude Code workshop VMs" \
    --yes -o none
}
MAX_ATTEMPTS=3
for ((attempt = 1; ; attempt++)); do
  log "Deploying stack $STACK_NAME, attempt $attempt/$MAX_ATTEMPTS (takes ~5 minutes)"
  if deploy_stack; then break; fi
  FAILED=$(az vm list -g "$RESOURCE_GROUP" --query "[?provisioningState=='Failed'].name" -o tsv)
  if [[ -z "$FAILED" || $attempt -ge $MAX_ATTEMPTS ]]; then
    die "Deployment failed (see error above). Fix the cause, then re-run: ./deploy.sh -r $PARAM_FILE"
  fi
  log "VMs failed to provision (transient Azure error): $(echo $FAILED). Deleting and retrying"
  for vm in $FAILED; do az vm delete -g "$RESOURCE_GROUP" -n "$vm" --yes -o none & done
  wait
done

# ---------------------------------------------------------------- credentials
log "Collecting public IPs / host names"
PIPS=$(az network public-ip list -g "$RESOURCE_GROUP" -o json \
  --query "[].{name:name, ip:ipAddress, fqdn:dnsSettings.fqdn}")
pv() { jq -r "$1" "$PARAM_FILE"; }

CSV="credentials/credentials-$TS.csv"
MD="credentials/credentials-$TS.md"
(umask 077; : >"$CSV"; : >"$MD")
echo "vm,role,username,password,host,ip,ssh,pg_user,pg_password,pg_url,code_server_url,app_url,demo_user_email,demo_user_password" >"$CSV"
{
  echo "# Workshop VMs ($TS)"
  echo
  echo "| VM | Rolle | SSH-User | SSH-Passwort | Host | IP | PG-User | PG-Passwort |"
  echo "|---|---|---|---|---|---|---|---|"
} >"$MD"
for ((i = 0; i < VM_COUNT; i++)); do
  n=$(printf %02d "$i")
  vm="vm-$NAME_PREFIX-$n"
  role=$([[ $i -eq 0 ]] && echo "Trainer" || echo "TN $n")
  fqdn=$(jq -r --arg p "$vm-pip" '.[] | select(.name==$p) | .fqdn' <<<"$PIPS")
  ip=$(jq -r --arg p "$vm-pip" '.[] | select(.name==$p) | .ip' <<<"$PIPS")
  sshpw=$(pv ".parameters.adminPasswords.value.values[$i]")
  pgpw=$(pv ".parameters.pgPasswords.value.values[$i]")
  demopw=$(pv ".parameters.appSecrets.value.demoUserPasswords[$i]")
  pgurl="postgres://$ADMIN_USER:$pgpw@$fqdn:5432/$ADMIN_USER"
  echo "$vm,$role,$ADMIN_USER,$sshpw,$fqdn,$ip,ssh $ADMIN_USER@$fqdn,$ADMIN_USER,$pgpw,$pgurl,https://$fqdn,https://$fqdn:8443,$DEMO_USER_EMAIL,$demopw" >>"$CSV"
  echo "| $vm | $role | \`$ADMIN_USER\` | \`$sshpw\` | \`$fqdn\` | $ip | \`$ADMIN_USER\` | \`$pgpw\` |" >>"$MD"
done
cat >>"$MD" <<EOF

- **SSH:** \`ssh $ADMIN_USER@<host>\`, dann SSH-Passwort eingeben.
- **Browser (falls SSH im Firmennetz blockiert ist):** \`https://<host>\` → VS Code inkl. Terminal, Passwort = SSH-Passwort.
- **Starter-Projekt:** \`~/starter\` (Abhängigkeiten installiert, DB migriert). \`cd ~/starter && npm run dev\` → \`https://<host>:8443\`. Der Demo-Login (\`DEMO_USER_EMAIL\` / \`DEMO_USER_PASSWORD\`) steht in \`~/starter/.env\`.
- **PostgreSQL** (DB \`$ADMIN_USER\`): \`postgres://$ADMIN_USER:<PG-Passwort>@<host>:5432/$ADMIN_USER\`; auf der VM selbst \`localhost\`, \`psql\` ohne Passwort (~/.pgpass).
- **mitmproxy-Demo:** \`claude-via-mitmproxy.sh "Hi"\` (vorher einmal \`claude auth login\`), Web-UI unter der ausgegebenen URL \`https://<host>:8081/?token=...\`.
- Offene Ports: 22, 80, 443 (code-server), 8443 (→ localhost:3000), 8081 (mitmweb), 8080, 18888, 5432.
EOF

log "Done. Credentials:"
cut -d, -f1-5,9 "$CSV" | column -t -s,
echo
echo "Demo app logins: per VM in ~/starter/.env (and in the CSV, column demo_user_password)"
echo "Files: infra/$CSV, infra/$MD (params incl. secrets: infra/$PARAM_FILE)"
echo "cloud-init installs the tooling in the background (~8-10 min after the VMs are up)."
echo "Check readiness with: ./verify.sh"
