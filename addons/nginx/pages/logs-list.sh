#!/bin/bash
# One row per website and log: the access log, the error log and (with the PHP addon) PHP errors.
. "$LP_ADDON_DIR/lib.sh"
LOGD=/var/log/nginx/litepanel
rows=()
size_of() { [ -f "$1" ] && du -h "$1" 2>/dev/null | cut -f1 || echo "-"; }
# A file in the home is looked at as the account.
home_size() { local s; s=$(runuser -u "$LP_USER" -- du -h "$1" 2>/dev/null | cut -f1) || true; echo "${s:--}"; }
for d in ${LP_DOMAINS:-}; do
  [ -f "$REG/$d" ] || continue
  st=Active; [ -e "$SUSP/$LP_USER" ] && st=Suspended
  for t in access error; do
    rows+=("{\"id\":\"$d:$t\",\"domain\":\"$d\",\"log\":\"$([ $t = access ] && echo Access || echo Error)\",\"size\":\"$(size_of "$LOGD/$d.$t.log")\",\"status\":\"$st\"}")
  done
  if [ -d /var/lib/litepanel-addons/installed/php ]; then
    rows+=("{\"id\":\"$d:php\",\"domain\":\"$d\",\"log\":\"PHP errors\",\"size\":\"$(home_size "/home/$LP_USER/logs/php-error.log")\",\"status\":\"$st\"}")
  fi
done
(IFS=,; echo "[${rows[*]}]")
