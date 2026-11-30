#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
# Settings for the hourly timer, which runs outside the panel.
env | grep '^LP_SETTING_' | sed 's/=\(.*\)/="\1"/' > "$LP_DATA_DIR/settings.env"; chmod 600 "$LP_DATA_DIR/settings.env"
for d in $(sites); do write_snippet "$d"; done
reload_nginx
echo "Saved."
