#!/bin/bash
# restore.sh <archive> "<parts|all>" [select] [--parent <reseller>] [--only <account>]
# Puts a backup back: recreates the account (and a reseller's accounts, or every
# account of a panel backup) when it is missing, then each part addon restores its part.
. "$LP_ADDON_DIR/lib.sh"
file=$1; parts=${2:-all}; sel=${3:-}; parent=""; only=""
shift 3 2>/dev/null || shift $#
while [ $# -gt 0 ]; do case "$1" in --parent) parent=$2; shift 2 ;; --only) only=$2; shift 2 ;; *) shift ;; esac; done
[ -f "$file" ] || { echo "No such backup" >&2; exit 1; }
install -d -m 700 "$STORE/.work"
w=$(mktemp -d "$STORE/.work/restore-XXXXXX"); trap 'rm -rf -- "${w:?}"' EXIT
tar -xzf "$file" -C "$w" --no-same-owner

# Backups from the first Backups addon (files and MariaDB only): read them the same way.
if [ ! -f "$w/manifest.json" ] && [ -f "$w/meta.txt" ]; then
  u=$(sed -n 's/^user=\([a-z0-9]*\).*/\1/p' "$w/meta.txt")
  mkdir -p "$w/files" "$w/databases/mariadb"
  [ -d "$w/$u" ] && tar -cf "$w/files/home.tar" -C "$w" "$u" && rm -rf -- "${w:?}/${u:?}"
  mv "$w"/databases/*.sql "$w/databases/mariadb/" 2>/dev/null || true
  printf '{"format":"litepanel-backup","version":1,"kind":"user","name":"%s","parts":["files","databases"]}' "$u" > "$w/manifest.json"
fi
read -r kind name < <(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); assert m.get("format")=="litepanel-backup", "not a litePanel backup"; print(m["kind"], m["name"])' "$w/manifest.json")
[ "$parts" = all ] && parts=$(available)

one() { # folder [parent]
  local a=$1 p=${2:-} u
  u=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["name"])' "$a/manifest.json")
  if [ -f "$a/account.json" ] && ! litepanel backup accounts | grep -q "\"username\": *\"$u\"\|\"username\":\"$u\""; then
    echo "Recreating $u…"
    litepanel backup import-account "$a/account.json" ${p:+--parent "$p"}
  fi
  if [ -f "$a/account.json" ] && python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["account"]["role"] != "user")' "$a/account.json" || [ "$kind" = user ]; then
    litepanel backup hooks backup.import "$(python3 -c 'import json,sys; print(json.dumps({"username": sys.argv[1], "dir": sys.argv[2], "parts": sys.argv[3].split(), "select": sys.argv[4]}))' "$u" "$a" "$parts" "$sel")"
  fi
  echo "$u: restored."
}
sub() { # archive [parent]
  local d; d=$(mktemp -d "$STORE/.work/sub-XXXXXX")
  tar -xzf "$1" -C "$d" --no-same-owner
  one "$d" "${2:-}"
  rm -rf -- "${d:?}"
}

case "$kind" in
  user|admin) one "$w" "$parent" ;;
  reseller)
    one "$w"
    for a in "$w"/accounts/*.tar.gz; do
      [ -e "$a" ] || continue
      [ -z "$only" ] || [ "$(basename "$a" .tar.gz)" = "$only" ] || continue
      sub "$a" "$name"
    done ;;
  panel)
    if [ -z "$only" ]; then
      echo "Settings…"; litepanel backup import-settings "$w/settings.json"
      if [ -d "$w/brand" ]; then install -d -o litepanel -g litepanel -m 755 /var/lib/litepanel/brand; cp -a "$w/brand/." /var/lib/litepanel/brand/; chown -R litepanel:litepanel /var/lib/litepanel/brand; fi
      for s in "$w"/addons/*.json; do
        [ -e "$s" ] || continue
        id=$(basename "$s" .json)
        [ -d "$ADDONS/installed/$id" ] && continue
        src=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("source", ""))' "$s")
        case "$src" in registry*) ;; *) echo "$id came from a local folder there: install it by hand."; continue ;; esac
        python3 -c 'import json,sys; json.dump(json.load(open(sys.argv[1])).get("settings", {}), open(sys.argv[2], "w"))' "$s" "$w/settings-$id.json"
        echo "Installing $id…"
        litepanel addon install "$id" --registry "${src#registry:}" --settings "$w/settings-$id.json" || echo "$id could not be installed." >&2
      done
    fi
    for u in $(python3 -c 'import json,sys; print(" ".join(a["username"] for a in json.load(open(sys.argv[1]))))' "$w/accounts/order.json"); do
      [ -z "$only" ] || [ "$u" = "$only" ] || continue
      [ -f "$w/accounts/$u.tar.gz" ] && sub "$w/accounts/$u.tar.gz"
    done ;;
esac
echo "Restore finished."
