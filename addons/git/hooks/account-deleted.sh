#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="${LP_EVENT_USERNAME:-}"; [[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] || exit 0
for f in "$REG/${u}__"*; do [ -f "$f" ] && systemctl stop "$(deploy_unit "$u" "$(get "$f" domain)")" >/dev/null 2>&1 || true; done
find "$REG" "$DEPLOY" "$LOGS" "$STEPS" -maxdepth 1 -type f -name "${u}__*" -delete 2>/dev/null || true
exit 0
