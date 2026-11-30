#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
old=$(cat "$BASE/version" 2>/dev/null || echo "?")
new="$BASE/www.new"
if [ -d "$new" ]; then find "$new" -mindepth 1 -delete; rmdir "$new"; fi
fetch_snappymail "$new"
cp "$WWW/include.php" "$new/include.php"
chown -R root:root "$new"; chmod -R go-w "$new"
mv "$WWW" "$BASE/www.old"; mv "$new" "$WWW"
find "$BASE/www.old" -mindepth 1 -delete; rmdir "$BASE/www.old"
reload_all
echo "SnappyMail $old -> $(cat "$BASE/version")"
