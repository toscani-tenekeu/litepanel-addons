#!/bin/bash
# Back to the server's PHP settings for one website.
. "$LP_ADDON_DIR/lib.sh"
detect
d="$LP_ROW_ID"
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your websites." >&2; exit 1 ;; esac
install -d -m 700 "$SITEINI"; touch "$SITEINI/$d"
old=$(cat "$SITEINI/$d")
rm -f -- "${SITEINI:?}/$d"
. "$LP_ADDON_DIR/pages/_apply.sh"
