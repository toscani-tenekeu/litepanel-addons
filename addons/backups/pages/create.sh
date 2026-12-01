#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"
want=""
for p in $PARTS_ALL; do v="LP_INPUT_$(echo "$p" | tr a-z A-Z)"; [ "${!v:-1}" = 1 ] && want="$want $p"; done
parts=$(pick_parts "$want")
[ -n "$parts" ] || { echo "Pick at least one part. Available here: $(available)." >&2; exit 1; }
background "lp-backup-$u" "$LP_ADDON_DIR/make.sh" account "$u" "$parts"
echo "Backing up $parts. It runs in the background: refresh this page in a moment."
