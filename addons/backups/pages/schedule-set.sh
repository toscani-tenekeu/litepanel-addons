#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; f="$LP_DATA_DIR/schedules/$u"
case "${LP_INPUT_FREQUENCY:-}" in Daily|Weekly|Off) freq=$LP_INPUT_FREQUENCY ;; *) echo "Pick how often." >&2; exit 1 ;; esac
want=""
for p in $PARTS_ALL; do v="LP_INPUT_$(echo "$p" | tr a-z A-Z)"; [ "${!v:-1}" = 1 ] && want="$want $p"; done
parts=$(pick_parts "$want")
last=0; [ -f "$f" ] && last=$(sed -n 's/^last=//p' "$f")
install -d -m 700 "$LP_DATA_DIR/schedules"
{ echo "freq=$freq"; printf 'parts=%q\n' "$parts"; echo "last=${last:-0}"; } > "$f"
if [ "$freq" = Off ]; then echo "Automatic backups are off for your account."; else echo "$freq backups of: ${parts// /, }."; fi
