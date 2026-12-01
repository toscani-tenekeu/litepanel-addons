#!/bin/bash
# make.sh account <user> "<parts>"   one account (a reseller: with its accounts)
# make.sh panel                      the whole panel: settings, addons, every account
. "$LP_ADDON_DIR/lib.sh"
kind=$1

# Writes one account's backup into folder $2 (no archive).
account_into() { # user work parts
  local u=$1 w=$2 parts=$3 role
  mkdir -p "$w"
  litepanel backup export-account "$u" > "$w/account.json"
  role=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["account"]["role"])' "$w/account.json")
  if [ "$role" = user ] && [ -n "$parts" ]; then
    litepanel backup hooks backup.export "$(python3 -c 'import json,sys; print(json.dumps({"username": sys.argv[1], "dir": sys.argv[2], "parts": sys.argv[3].split()}))' "$u" "$w" "$parts")"
  fi
  if [ "$role" = reseller ]; then
    mkdir -p "$w/accounts"
    for sub in $(litepanel backup accounts --reseller "$u" | python3 -c 'import json,sys; print(" ".join(a["username"] for a in json.load(sys.stdin) if a["role"] == "user"))'); do
      account_into "$sub" "$w/accounts/$sub" "$parts"
      pack "$w/accounts/$sub" "$w/accounts/$sub.tar.gz" account "$sub" "$parts"
      rm -rf -- "${w:?}/accounts/${sub:?}"
    done
  fi
  echo "$role"
}

# Writes manifest.json, then the archive with the manifest first (quick to read back).
pack() { # work out kind name parts
  local w=$1 out=$2 kind=$3 name=$4 parts=$5 present="" p
  for p in $parts; do [ -e "$w/$p" ] && present="$present $p"; done
  python3 - "$w/manifest.json" "$kind" "$name" "${present# }" <<'PY'
import json, socket, subprocess, sys, time
path, kind, name, parts = sys.argv[1:5]
ver = subprocess.run(["litepanel", "version"], capture_output=True, text=True).stdout.strip()
json.dump({"format": "litepanel-backup", "version": 1, "kind": kind, "name": name, "parts": parts.split(),
           "created": int(time.time()), "host": socket.getfqdn(), "panel": ver}, open(path, "w"), indent=1)
PY
  ( cd "$w" && tar -czf "$out.part" manifest.json $(ls -A | grep -vx manifest.json) )
  mv -f "$out.part" "$out"; chmod 600 "$out"
  cp "$w/manifest.json" "$out.json"; chmod 600 "$out.json"
}

prune() { # folder prefix keep
  ls -1t "$1/$2"-*.tar.gz 2>/dev/null | tail -n +$(($3 + 1)) | while read -r f; do rm -f -- "$f" "$f.json"; done
}

push() { # file subfolder
  if remote_dir; then
    ( . "$ADDONS/installed/backup-remote/lib.sh"; push_file "$1" "$2" ) || echo "The copy to the remote storage failed (the backup is kept here)." >&2
  fi
}

ts=$(date +%Y%m%d-%H%M%S)
install -d -m 700 "$STORE" "$STORE/.work"
if [ "$kind" = account ]; then
  u=$2; parts=$(pick_parts "${3:-$PARTS_ALL}")
  valid_user "$u" || { echo "Invalid account" >&2; exit 1; }
  install -d -m 700 "$STORE/$u"
  w=$(mktemp -d "$STORE/.work/$u-XXXXXX"); trap 'rm -rf -- "${w:?}"' EXIT
  echo "Backing up $u ($parts)…"
  role=$(account_into "$u" "$w" "$parts" | tail -1)
  out="$STORE/$u/$u-$ts.tar.gz"
  pack "$w" "$out" "$role" "$u" "$parts"
  prune "$STORE/$u" "$u" "$(num "${LP_SETTING_KEEP:-}" 7)"
  echo "$u: $(du -h "$out" | cut -f1) saved."
  push "$out" "$u"
else
  install -d -m 700 "$STORE/_panel"
  w=$(mktemp -d "$STORE/.work/panel-XXXXXX"); trap 'rm -rf -- "${w:?}"' EXIT
  mkdir -p "$w/addons" "$w/brand" "$w/accounts"
  litepanel backup export-settings > "$w/settings.json"
  cp -a "$ADDONS"/state/*.json "$w/addons/" 2>/dev/null || true
  cp -a /var/lib/litepanel/brand/. "$w/brand/" 2>/dev/null || true
  litepanel backup accounts > "$w/accounts/order.json"
  for u in $(python3 -c 'import json,sys; print(" ".join(a["username"] for a in json.load(open(sys.argv[1])) if a["role"] != "reseller"))' "$w/accounts/order.json") \
           $(python3 -c 'import json,sys; print(" ".join(a["username"] for a in json.load(open(sys.argv[1])) if a["role"] == "reseller"))' "$w/accounts/order.json"); do
    echo "Backing up $u…"
    # Resellers are saved alone here: their accounts have their own entries.
    a=$(mktemp -d "$STORE/.work/p-$u-XXXXXX")
    litepanel backup export-account "$u" > "$a/account.json"
    if python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["account"]["role"] != "user")' "$a/account.json"; then
      litepanel backup hooks backup.export "$(python3 -c 'import json,sys; print(json.dumps({"username": sys.argv[1], "dir": sys.argv[2], "parts": sys.argv[3].split()}))' "$u" "$a" "$(available)")"
    fi
    pack "$a" "$w/accounts/$u.tar.gz" account "$u" "$(available)"
    rm -rf -- "${a:?}"
  done
  out="$STORE/_panel/panel-$ts.tar.gz"
  pack "$w" "$out" panel "panel" "$(available)"
  prune "$STORE/_panel" panel "$(num "${LP_SETTING_PANEL_KEEP:-}" 3)"
  echo "Whole panel: $(du -h "$out" | cut -f1) saved."
  push "$out" _panel
fi
