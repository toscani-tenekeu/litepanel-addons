#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ct="$LP_ROW_ID"
[[ "$ct" == "lp-$LP_USER-"* ]] || { echo "Not your VPS." >&2; exit 1; }
if [ -e "$WORK/$ct" ] && grep -q '^ERROR: ' "$WORK/$ct"; then rm -f -- "$WORK/$ct"; incus delete --force "$ct" >/dev/null 2>&1 || true; echo "Removed."; exit 0; fi
mine "$ct" || { echo "Not your VPS." >&2; exit 1; }
incus delete --force "$ct"
echo "Deleted."
