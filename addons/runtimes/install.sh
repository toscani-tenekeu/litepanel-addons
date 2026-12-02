#!/bin/bash
# Retired: the apps move to the nodejs, python and ruby addons. For each language that has apps here,
# the matching addon is installed (from the official catalog) with the settings these apps used.
# It runs after this install ends, in the background, because the agent is busy until then.
set -uo pipefail
cd /
DATA=/var/lib/litepanel-addons/data/runtimes
STATE=/var/lib/litepanel-addons/state/runtimes.json
OUT="$DATA/migrate.log"
install -d -m 700 "$DATA"
want=""
for f in "$DATA"/apps/*/*; do
  [ -f "$f" ] || continue
  case "$(sed -n 's/^runtime=//p' "$f" | head -1)" in
    Node.js*) id=nodejs ;; Python*) id=python ;; Ruby*) id=ruby ;; *) continue ;;
  esac
  case " $want " in *" $id "*) ;; *) want="$want $id" ;; esac
done
[ -n "$want" ] || { echo "No apps to move."; exit 0; }
echo "The apps are moving to their new addons; see $OUT"
export WANT="$want" STATE DATA
setsid -f bash -c '
  sleep 5
  for id in $WANT; do
    case "$id" in nodejs) k=node_versions ;; python) k=python_versions ;; *) k=ruby_versions ;; esac
    python3 - "$k" > "$DATA/settings-$id.json" <<PY || echo "{}" > "$DATA/settings-$id.json"
import json, sys
try:
    s = json.load(open("$STATE"))["settings"]
    out = {k: s[k] for k in (sys.argv[1], "max_apps") if k in s}
except Exception:
    out = {}
print(json.dumps(out))
PY
    litepanel addon install "$id" --settings "$DATA/settings-$id.json"
    rm -f -- "$DATA/settings-$id.json"
  done
' >> "$OUT" 2>&1 < /dev/null
exit 0
