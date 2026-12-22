#!/bin/bash
# Load local secrets and run an Ansible playbook. Secrets are never printed.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ -f "$ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT/.env"
  set +a
fi

if [[ -z "${WIN11_ADMIN_PASSWORD:-}" && -f "$ROOT/ansible/secrets.yml" ]]; then
  :
elif [[ -z "${WIN11_ADMIN_PASSWORD:-}" ]]; then
  echo "Set WIN11_ADMIN_PASSWORD in .env or create ansible/secrets.yml" >&2
  exit 1
fi

export ANSIBLE_CONFIG="$ROOT/ansible.cfg"
export WIN11_ADMIN_PASSWORD
PLAYBOOK="${1:-ansible/site.yml}"
shift || true

exec ansible-playbook "$PLAYBOOK" "$@"
