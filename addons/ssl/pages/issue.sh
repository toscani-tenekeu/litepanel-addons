#!/bin/bash
# Gets (or renews) the certificate of one of the account's websites.
. "$LP_ADDON_DIR/lib.sh"
d="$LP_ROW_ID"
own_site "$d" || exit 1
issue "$d" || { echo "Let's Encrypt could not check $d. Make sure it points to this server." >&2; exit 1; }
