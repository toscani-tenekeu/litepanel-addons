# Shared by the VPS addon scripts.
set -euo pipefail
cd /
WORK="$LP_DATA_DIR/creating"   # creating/<container> while it is being made
num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
pubhost() { local h="${LP_SETTING_PUBLIC_HOST:-}"; [ -n "$h" ] || h=$(hostname -f 2>/dev/null || hostname); echo "$h"; }
genpass() { head -c 96 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-18; }
# Containers are named lp-<account>-<name> and tagged with their owner.
cname() { echo "lp-$1-$2"; }
owner_of() { incus config get "$1" user.litepanel.owner 2>/dev/null || true; }
mine() { [ "$(owner_of "$1")" = "$LP_USER" ] && [[ "$1" == "lp-$LP_USER-"* ]]; }
of_user() { incus list --format json 2>/dev/null | jq -r --arg u "$1" '.[] | select(.config["user.litepanel.owner"] == $u) | .name'; }
used_ports() { incus list --format json 2>/dev/null | jq -r '.[].config["user.litepanel.sshport"] // empty'; }
next_port() {
  local p; p=$(num "${LP_SETTING_PORT_START:-}" 22100)
  local used; used=" $(used_ports | tr '\n' ' ') "
  while [[ "$used" == *" $p "* ]] || ss -ltnH "( sport = :$p )" 2>/dev/null | grep -q .; do p=$((p + 1)); done
  echo "$p"
}
background() {
  local unit=$1; shift
  systemd-run --quiet --unit="$unit" --collect "$@"
  # Shows in the account's tasks, where it can be stopped.
  litepanel task register --user "${LP_USER:-admin}" --title "Creating server ${unit#lp-vps-}" --unit "$unit" >/dev/null 2>&1 || true
}
