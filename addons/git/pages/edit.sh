#!/bin/bash
# Empty fields keep their value; "-" in "After each pull" removes the steps.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$LP_ROW_ID"; f=$(reg_file "$u" "$d"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
b="${LP_INPUT_BRANCH:-}"
if [ -n "$b" ]; then
  valid_branch "$b" || { echo "Invalid branch name." >&2; exit 1; }
  sed -i "s|^branch=.*|branch=$b|" "$f"
fi
[ -z "${LP_INPUT_DEPLOY:-}" ] || set_deploy "$u" "$d" "$LP_INPUT_DEPLOY"
case "${LP_INPUT_DETECT:-}" in 1|true) set_deploy "$u" "$d" "$(detect_deploy "$u" "$(dir_of "$u" "$d")")" ;; esac
echo "Saved. Pull now runs the update with these settings."
echo "After each pull:"
if [ -s "$DEPLOY/${u}__$d" ]; then cat "$DEPLOY/${u}__$d"; else echo "(nothing)"; fi
