#!/bin/bash
# PHP settings of one website. Empty fields keep what the website has now.
. "$LP_ADDON_DIR/lib.sh"
detect
d="$LP_ROW_ID"
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your websites." >&2; exit 1 ;; esac
[ -f "/var/lib/litepanel-addons/data/nginx/sites/$d" ] || { echo "Pick one of your websites." >&2; exit 1; }
install -d -m 700 "$SITEINI"; touch "$SITEINI/$d"
declare -A cur=()
while IFS='=' read -r k v; do [ -n "$k" ] && cur[$k]=$v; done < "$SITEINI/$d"
cap_mem=$(num "${LP_SETTING_CAP_MEMORY_MB:-}" 512); cap_up=$(num "${LP_SETTING_CAP_UPLOAD_MB:-}" 1024); cap_time=$(num "${LP_SETTING_CAP_EXEC_SECONDS:-}" 600)
want() { # key input cap unit label
  local v="${2%%.*}"
  [ -n "$v" ] || return 0
  case "$v" in *[!0-9]*) echo "$5 must be a whole number." >&2; exit 1 ;; esac
  [ "$v" -ge 1 ] || { echo "$5 must be at least 1." >&2; exit 1; }
  [ "$v" -le "$3" ] || { echo "$5 can be at most $3 on this server." >&2; exit 1; }
  cur[$1]="$v$4"
}
want memory_limit "${LP_INPUT_MEMORY:-}" "$cap_mem" M "Memory"
want upload_max_filesize "${LP_INPUT_UPLOAD:-}" "$cap_up" M "Upload size"
want post_max_size "${LP_INPUT_POST:-}" "$cap_up" M "Post size"
want max_execution_time "${LP_INPUT_TIME:-}" "$cap_time" "" "Run time"
up="${cur[upload_max_filesize]:-}"; po="${cur[post_max_size]:-}"
if [ -n "$up" ] && [ -n "$po" ] && [ "${po%M}" -lt "${up%M}" ]; then echo "Post size must be at least the upload size." >&2; exit 1; fi
old=$(cat "$SITEINI/$d")
{ for k in memory_limit upload_max_filesize post_max_size max_execution_time; do [ -n "${cur[$k]:-}" ] && echo "$k=${cur[$k]}"; done; } > "$SITEINI/$d" || true
chmod 600 "$SITEINI/$d"
. "$LP_ADDON_DIR/pages/_apply.sh"
