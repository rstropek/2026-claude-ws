# Shared defaults for deploy.sh / verify.sh / destroy.sh.
# Every value can be overridden via environment variable, e.g.
#   PARTICIPANTS=14 VM_SIZE=Standard_D4s_v5 ./deploy.sh
RESOURCE_GROUP="${RESOURCE_GROUP:-rg-claude-workshop}"
LOCATION="${LOCATION:-swedencentral}"
PARTICIPANTS="${PARTICIPANTS:-12}"          # +1 VM for the trainer (vm-...-00)
VM_SIZE="${VM_SIZE:-Standard_D2s_v5}"
NAME_PREFIX="${NAME_PREFIX:-claude}"
ADMIN_USER="${ADMIN_USER:-dev}"
STACK_NAME="${STACK_NAME:-stack-claude-workshop}"
DEMO_USER_EMAIL="${DEMO_USER_EMAIL:-demo@example.com}"   # starter app login, same on all VMs
STARTER_REPO="${STARTER_REPO:-https://github.com/rstropek/2026-claude-ws.git}"  # its starter/ -> ~/starter
STARTER_REF="${STARTER_REF:-main}"
