# Shared by the backup addon scripts.
set -euo pipefail
# Steps run as the account's user must not start in the root-only addon folder.
cd /
STORE=/var/backups/litepanel
CONF=/etc/litepanel/backup.conf

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
members() { getent group litepanel-users | cut -d: -f4 | tr ',' '\n' | sed '/^$/d'; }
human() {
  local s=$1
  if [ "$s" -ge 1073741824 ]; then echo "$((s / 1073741824)).$(((s % 1073741824) * 10 / 1073741824)) GB"
  elif [ "$s" -ge 1048576 ]; then echo "$((s / 1048576)) MB"
  else echo "$((s / 1024)) KB"; fi
}
# Backup files are named <user>-<YYYYmmdd-HHMMSS>.tar.gz
valid_backup() { [[ "$1" =~ ^${2}-[0-9]{8}-[0-9]{6}\.tar\.gz$ ]]; }

# Saves the settings for the timer, which runs outside the panel.
write_conf() {
  install -d -m 700 /etc/litepanel
  {
    echo "# Managed by litePanel (backup addon)."
    echo "KEEP=$(num "${LP_SETTING_KEEP:-}" 7)"
    if [ "${LP_SETTING_REMOTE:-0}" = 1 ]; then echo "REMOTE=1"; else echo "REMOTE=0"; fi
    printf 'REMOTE_HOST=%q\n' "${LP_SETTING_REMOTE_HOST:-}"
    echo "REMOTE_PORT=$(num "${LP_SETTING_REMOTE_PORT:-}" 22)"
    printf 'REMOTE_USER=%q\n' "${LP_SETTING_REMOTE_USER:-}"
    printf 'REMOTE_PATH=%q\n' "${LP_SETTING_REMOTE_PATH:-litepanel-backups}"
    printf 'KEY=%q\n' "$LP_DATA_DIR/id_ed25519"
  } > "$CONF"
  chmod 600 "$CONF"
}

# Runs a script in the background as its own systemd unit.
background() { # unit-name script args...
  local unit=$1
  shift
  if systemctl is-active --quiet "$unit"; then echo "Already running."; return 0; fi
  systemd-run --quiet --unit="$unit" --collect --property=Nice=10 --property=IOSchedulingClass=idle /bin/bash "$@"
}
