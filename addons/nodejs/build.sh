#!/bin/bash
# Runs in a transient systemd unit (started by start_build): installs, builds, then restarts one app.
. "$LP_ADDON_DIR/lib.sh"
u=${1:?}; n=${2:?}
[[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] && [[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$APPS/$u/$n" ] || exit 1
run_build "$u" "$n"
