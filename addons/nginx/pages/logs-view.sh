#!/bin/bash
# Shows the last lines of one log, newest first. Only the account's own websites.
. "$LP_ADDON_DIR/lib.sh"
LOGD=/var/log/nginx/litepanel
d="${LP_ROW_ID%%:*}"; t="${LP_ROW_ID##*:}"
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your websites." >&2; exit 1 ;; esac
[[ "$d" =~ ^[a-z0-9.-]+$ ]] || { echo "Pick one of your websites." >&2; exit 1; }
n="${LP_INPUT_LINES:-200}"; n="${n%% *}"; case "$n" in ''|*[!0-9]*) n=200 ;; esac
[ "$n" -le 1000 ] || n=1000
q="${LP_INPUT_FILTER:-}"
case "$t" in
  access|error) f="$LOGD/$d.$t.log"; [ -f "$f" ] || { echo "No $t log yet for $d."; exit 0; }
    reader() { tail -n 20000 -- "$f"; } ;;
  php) f="/home/$LP_USER/logs/php-error.log"
    reader() { runuser -u "$LP_USER" -- tail -n 20000 -- "$f" 2>/dev/null; }
    runuser -u "$LP_USER" -- test -f "$f" || { echo "No PHP errors logged yet."; exit 0; } ;;
  *) echo "Unknown log." >&2; exit 1 ;;
esac
out=$(reader | { if [ -n "$q" ]; then grep -aF -- "$q" || true; else cat; fi; } | tail -n "$n" | tac | cut -c1-600)
[ -n "$out" ] && printf '%s\n' "$out" || echo "Nothing matches."
