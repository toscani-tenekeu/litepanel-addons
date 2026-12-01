#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"
exists_user "$u" && { echo "Redis is already on for this account." >&2; exit 1; }
pass="${LP_INPUT_PASSWORD:-}"; shown=0
if [ -z "$pass" ]; then pass=$(genpass); shown=1; fi
check_pass "$pass" || { echo "The password can use letters, digits and !#%+,.:=?@^_~- (8 to 64 characters)." >&2; exit 1; }
# Only its own keys and channels; no admin or dangerous commands, no other databases.
rc ACL SETUSER "$u" reset on ">$pass" "~$u:*" "&$u:*" +@all -@admin -@dangerous -select -flushall -flushdb >/dev/null
rc ACL SAVE >/dev/null
echo "Redis is on for $u."
echo "Host: 127.0.0.1   Port: 6379   User: $u   Keys: $u:*"
if [ "$shown" = 1 ]; then echo "Password: $pass   (shown only once)"; fi
