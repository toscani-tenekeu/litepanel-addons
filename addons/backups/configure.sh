#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
# Settings for the timer, which runs outside the panel.
install -d -m 700 "$LP_DATA_DIR"
{ for k in HOUR KEEP DEFAULT_FREQUENCY PANEL_WEEKLY PANEL_KEEP; do v="LP_SETTING_$k"; printf 'LP_SETTING_%s=%s\n' "$k" "${!v:-}"; done; } > "$LP_DATA_DIR/settings.env"
chmod 600 "$LP_DATA_DIR/settings.env"
echo "Saved."
