# Shared by the Backups addon scripts.
#
# A backup is one .tar.gz in /var/backups/litepanel/<account>/, holding:
#   manifest.json   what it is (format litepanel-backup v1, kind, parts, date...)
#   account.json    the account as litePanel knows it (litepanel backup export-account)
#   files/ databases/ mail/ dns/ ...   one folder per part, written by the part addons
#   accounts/<name>.tar.gz             (a reseller's or the panel's) each account's own backup
# Whole-panel backups (in _panel/) also hold settings.json, addons/ and brand/.
set -euo pipefail
cd /
STORE=/var/backups/litepanel
ADDONS=/var/lib/litepanel-addons
PARTS_ALL="files databases mail dns"
SELF="$ADDONS/installed/backups"

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
valid_user() { [[ "$1" =~ ^[a-z][a-z0-9]{2,15}$ ]] || [ "$1" = admin ]; }
valid_file() { [[ "$1" =~ ^[a-z][a-z0-9]{0,15}-[0-9]{8}-[0-9]{6}\.tar\.gz$ ]]; }
human() {
  local s=$1
  if [ "$s" -ge 1073741824 ]; then echo "$((s / 1073741824)).$(((s % 1073741824) * 10 / 1073741824)) GB"
  elif [ "$s" -ge 1048576 ]; then echo "$((s / 1048576)) MB"
  else echo "$(((s + 1023) / 1024)) KB"; fi
}
# Parts this server can back up: one part addon each.
available() {
  local p out=""
  for p in $PARTS_ALL; do [ -d "$ADDONS/installed/backup-$p" ] && out="$out $p"; done
  echo "${out# }"
}
# "files, databases" or the bool inputs -> "files databases", only available ones.
pick_parts() {
  local p out="" avail; avail=" $(available) "
  for p in $1; do case "$avail" in *" $p "*) out="$out $p" ;; esac; done
  echo "${out# }"
}
json_str() { python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$1"; }
manifest_of() { # file -> the manifest (kept next to the archive)
  local f=$1
  if [ ! -s "$f.json" ]; then tar -xzOf "$f" --occurrence=1 manifest.json > "$f.json" 2>/dev/null || echo '{}' > "$f.json"; fi
  cat "$f.json"
}
remote_dir() { [ -f "$ADDONS/installed/backup-remote/lib.sh" ]; }
# Runs a script as its own systemd unit, so it outlives the page and can be stopped.
background() { # unit script args...
  local unit=$1; shift
  if systemctl is-active --quiet "$unit"; then echo "Something is already running for this account. Wait for it to finish, or stop it." >&2; return 1; fi
  systemd-run --quiet --unit="$unit" --collect --property=Nice=10 --property=IOSchedulingClass=idle \
    --setenv=LP_ADDON_DIR="$LP_ADDON_DIR" --setenv=LP_DATA_DIR="$LP_DATA_DIR" --setenv=LP_SETTING_KEEP="${LP_SETTING_KEEP:-}" \
    --setenv=LP_SETTING_PANEL_KEEP="${LP_SETTING_PANEL_KEEP:-}" /bin/bash "$@"
  task_of "$unit"
}
# Shows the job in the panel's tasks (the account's, or the admin's), where it can be stopped.
task_of() { # unit
  local unit=$1 who title
  case "$unit" in
    lp-backup-panel) title="Whole-panel backup" ;;
    lp-backup-all) title="Scheduled backups" ;;
    lp-backup-*) title="Backup of ${unit#lp-backup-}" ;;
    lp-restore-panel) title="Restore from a whole-panel backup" ;;
    lp-restore-*) title="Restore for ${unit#lp-restore-}" ;;
    *) title="$unit" ;;
  esac
  who="${LP_USER:-}"
  litepanel task register --user "${who:-admin}" --title "$title" --unit "$unit" >/dev/null 2>&1 || true
}
running() { systemctl is-active --quiet "lp-backup-$1" || systemctl is-active --quiet "lp-restore-$1"; }
