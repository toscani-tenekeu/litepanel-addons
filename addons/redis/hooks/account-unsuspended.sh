#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_EVENT_USERNAME"
if exists_user "$u"; then rc ACL SETUSER "$u" on >/dev/null; rc ACL SAVE >/dev/null; fi
exit 0
