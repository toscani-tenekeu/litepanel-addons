#!/bin/bash
# Retired: replaced by the backups addon. Old archives in /var/backups/litepanel are never touched
# (the Backups addon lists and restores them). The old daily timer is turned off, then Backups
# (and Backup: remote copy, when SFTP was used) are installed from the official catalog with the old
# schedule and remote server. Addons that are already installed keep their own settings.
# Runs after this install ends, in the background, because the agent is busy until then.
set -uo pipefail
cd /
ID=backup
ROOT=/var/lib/litepanel-addons
DATA=$ROOT/data/$ID
STATE=$ROOT/state/$ID.json
OUT="$DATA/migrate.log"
install -d -m 700 "$DATA"
# The old timer would back up a second time every day.
systemctl disable --now litepanel-backup.timer >/dev/null 2>&1 || true
rm -f -- /etc/systemd/system/litepanel-backup.timer /etc/systemd/system/litepanel-backup.service /etc/litepanel/backup.conf
systemctl daemon-reload >/dev/null 2>&1 || true
echo "Backups is taking over; see $OUT. Old backups in /var/backups/litepanel are kept."
export ROOT DATA STATE
setsid -f bash -c '
  sleep 5
  settings() { # addon-id -> settings json from the old addon (empty when not mappable)
    python3 - "$1" > "$DATA/settings-$1.json" <<PY || echo "{}" > "$DATA/settings-$1.json"
import json, sys
try:
    s = json.load(open("$STATE"))["settings"]
except Exception:
    s = {}
out = {}
if sys.argv[1] == "backups":
    for k in ("hour", "keep"):
        if k in s: out[k] = int(s[k])
elif s.get("remote") and s.get("remote_host") and s.get("remote_user"):
    out = {"kind": "SFTP", "host": s["remote_host"], "port": int(s.get("remote_port", 22)), "user": s["remote_user"], "path": s.get("remote_path") or "litepanel-backups"}
print(json.dumps(out))
PY
  }
  has_remote() { [ "$(python3 -c "import json;s=json.load(open(\"$STATE\"))[\"settings\"];print(1 if s.get(\"remote\") and s.get(\"remote_host\") else 0)" 2>/dev/null)" = 1 ]; }
  if [ ! -d "$ROOT/installed/backups" ]; then
    settings backups
    litepanel addon install backups --settings "$DATA/settings-backups.json"
  fi
  if has_remote && [ ! -d "$ROOT/installed/backup-remote" ]; then
    # Reuse the old SSH key so the remote server keeps accepting this one.
    R=$ROOT/data/backup-remote
    if [ -f "$DATA/id_ed25519" ] && [ ! -f "$R/id_ed25519" ]; then
      install -d -m 700 "$R"
      cp -p "$DATA/id_ed25519" "$DATA/id_ed25519.pub" "$R/"
    fi
    settings backup-remote
    litepanel addon install backup-remote --settings "$DATA/settings-backup-remote.json"
  fi
  rm -f -- "$DATA"/settings-*.json
' >> "$OUT" 2>&1 < /dev/null
exit 0
