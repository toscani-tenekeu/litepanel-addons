#!/bin/bash
# Runs in a transient systemd unit (started by start_deploy): pull, deploy steps, restart of the apps.
. "$LP_ADDON_DIR/lib.sh"
u=${1:?}; d=${2:?}
[[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] && [ -f "$(reg_file "$u" "$d")" ] && id "$u" >/dev/null 2>&1 || exit 1
run_deploy "$u" "$d" "${3:-}"
