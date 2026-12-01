#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_EVENT_USERNAME"
if exists_user "$u"; then rc ACL SETUSER "$u" off >/dev/null; rc CLIENT KILL USER "$u" >/dev/null 2>&1 || true; rc ACL SAVE >/dev/null; fi
exit 0
