#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted files || exit 0
id "$u" >/dev/null 2>&1 || exit 0
mkdir -p "$dir/files"
# tar exits 1 when a file changed while it was read; the backup is still usable.
tar -cf "$dir/files/home.tar" --warning=no-file-changed -C /home \
  --exclude="$u/tmp" --exclude="$u/backups" --exclude="$u/mail" --exclude="$u/.cache" --exclude="$u/.npm" "$u" || [ $? -eq 1 ]
echo "files: $(du -sh "$dir/files/home.tar" | cut -f1)"
