#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
v=$(latest); cur=$(cat "$BASE/version" 2>/dev/null || true)
if [ -n "$v" ] && [ "$v" = "$cur" ]; then echo "Already the latest phpMyAdmin ($v)."; exit 0; fi
fetch_pma "$v"
write_config
reload_all
echo "phpMyAdmin $v is ready at https://$(host)/phpmyadmin/"
