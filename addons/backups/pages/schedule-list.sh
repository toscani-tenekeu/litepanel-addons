#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; f="$LP_DATA_DIR/schedules/$u"
freq="${LP_SETTING_DEFAULT_FREQUENCY:-Daily}"; parts=$(available); last=0
[ -f "$f" ] && . "$f"
when=Never; [ "$last" -gt 0 ] && when=$(date -d "@$last" '+%Y-%m-%d %H:%M')
printf '[{"id":"schedule","frequency":%s,"parts":%s,"hour":"%02d:00","last":%s}]\n' "$(json_str "$freq")" "$(json_str "${parts// /, }")" "$(num "${LP_SETTING_HOUR:-}" 3)" "$(json_str "$when")"
