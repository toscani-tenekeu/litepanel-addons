#!/bin/bash
# Hourly: backs up the accounts whose schedule is due (their own choice, or the default).
. "$LP_ADDON_DIR/lib.sh"
hour=$(num "${LP_SETTING_HOUR:-}" 3)
[ "$(date +%-H)" = "$hour" ] || [ "${1:-}" = --now ] || exit 0
now=$(date +%s)
for u in $(getent group litepanel-users | cut -d: -f4 | tr ',' ' '); do
  valid_user "$u" || continue
  f="$LP_DATA_DIR/schedules/$u"
  freq="${LP_SETTING_DEFAULT_FREQUENCY:-Daily}"; parts=$(available); last=0
  if [ -f "$f" ]; then . "$f"; fi
  case "$freq" in Daily) gap=72000 ;; Weekly) gap=597600 ;; *) continue ;; esac
  [ $((now - last)) -ge $gap ] || continue
  bash "$LP_ADDON_DIR/make.sh" account "$u" "$parts" || echo "$u: backup failed" >&2
  install -d -m 700 "$LP_DATA_DIR/schedules"
  { echo "freq=$freq"; printf 'parts=%q\n' "$parts"; echo "last=$now"; } > "$f.new" && mv -f "$f.new" "$f"
done
if [ "${LP_SETTING_PANEL_WEEKLY:-1}" = 1 ] && [ "$(date +%u)" = 7 ]; then
  bash "$LP_ADDON_DIR/make.sh" panel || echo "panel backup failed" >&2
fi
