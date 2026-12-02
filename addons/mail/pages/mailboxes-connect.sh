#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
addr="$LP_ROW_ID"
[ "$(mb_user "$addr")" = "$LP_USER" ] || { echo "Not your email account." >&2; exit 1; }
h=$(mailhost)
echo "Incoming: IMAP $h port 993 (SSL/TLS) or POP3 port 995 (SSL/TLS)."
echo "Outgoing: SMTP $h port 587 (STARTTLS) or 465 (SSL/TLS)."
echo "Username: $addr. Password: the one of this email account."
