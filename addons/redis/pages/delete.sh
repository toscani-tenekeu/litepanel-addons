#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; [ "$LP_ROW_ID" = "$u" ] || { echo "Not yours." >&2; exit 1; }
rc ACL DELUSER "$u" >/dev/null
rc ACL SAVE >/dev/null
rc --scan --pattern "$u:*" 2>/dev/null | while read -r k; do rc UNLINK "$k" >/dev/null; done
echo "Redis is off for this account; its keys are deleted."
