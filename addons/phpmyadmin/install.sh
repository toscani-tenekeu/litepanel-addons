#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
id "$PUSER" >/dev/null 2>&1 || useradd --system --no-create-home --home-dir "$BASE" --shell /usr/sbin/nologin "$PUSER"
install -d -m 755 -o root -g root "$BASE"   # nginx serves the static files
install -d -m 700 -o "$PUSER" -g "$PUSER" "$TMPD"
v=$(latest)
[ -n "$v" ] || { echo "Could not find the latest phpMyAdmin version." >&2; exit 1; }
fetch_pma "$v"
write_config
. "$LP_ADDON_DIR/configure.sh"
