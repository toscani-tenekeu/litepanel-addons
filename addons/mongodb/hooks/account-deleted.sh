#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
LP_USER="$LP_EVENT_USERNAME"
for d in $(dbs_of "$LP_USER"); do own "$d" && mjs "const x = db0.getSiblingDB('$d'); try { x.dropUser('$d') } catch (e) {}; x.dropDatabase()" >/dev/null || true; done
rm -f "$REGD/$LP_USER"
exit 0
