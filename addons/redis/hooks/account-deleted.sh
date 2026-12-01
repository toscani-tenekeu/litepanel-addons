#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_EVENT_USERNAME"
if exists_user "$u"; then
  rc ACL DELUSER "$u" >/dev/null; rc ACL SAVE >/dev/null
  rc --scan --pattern "$u:*" 2>/dev/null | while read -r k; do rc UNLINK "$k" >/dev/null; done
fi
exit 0
