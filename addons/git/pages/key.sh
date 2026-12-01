#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_key "$LP_USER"
echo "Add this key to your repository as a read-only deploy key (GitHub: Settings → Deploy keys):"
echo
cat "$(key_of "$LP_USER").pub"
