#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_key "$LP_USER"
echo "Add this key to your repository as a read-only deploy key (GitHub: Settings → Deploy keys):"
echo
# Read as the account: the file is in its home.
as_user "$LP_USER" cat "$(key_of "$LP_USER").pub"
