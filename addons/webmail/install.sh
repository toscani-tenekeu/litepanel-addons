#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
id "$WUSER" >/dev/null 2>&1 || useradd --system --no-create-home --home-dir "$BASE" --shell /usr/sbin/nologin "$WUSER"
install -d -m 755 "$BASE"
install -d -m 700 -o "$WUSER" -g "$WUSER" "$DATA" "$DATA/tmp"
if [ ! -f "$WWW/index.php" ]; then fetch_snappymail "$WWW"; fi
chown -R root:root "$WWW"; chmod -R go-w "$WWW"
# Keep SnappyMail's data outside the web folder.
printf '<?php\ndefine("APP_DATA_FOLDER_PATH", "%s/");\n' "$DATA" > "$WWW/include.php"
bash "$LP_ADDON_DIR/configure.sh"
