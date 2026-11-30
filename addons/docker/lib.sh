# Shared by the Docker addon scripts.
set -euo pipefail
cd /
STACKS=/opt/litepanel-stacks
valid_stack() { [[ "$1" =~ ^[a-z0-9][a-z0-9_-]{0,39}$ ]] && [ -f "$STACKS/$1/compose.yaml" ]; }
dc() { local n=$1; shift; docker compose -p "lp-$n" --project-directory "$STACKS/$n" -f "$STACKS/$n/compose.yaml" "$@"; }
background() {
  local unit=$1; shift
  if systemctl is-active --quiet "$unit"; then echo "Already running."; return 0; fi
  systemd-run --quiet --unit="$unit" --collect "$@"
}
