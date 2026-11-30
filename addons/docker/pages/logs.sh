#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
valid_stack "$LP_ROW_ID" || { echo "Unknown stack" >&2; exit 1; }
if [ -s "$STACKS/$LP_ROW_ID/.last.log" ]; then echo "--- last start or update:"; tail -15 "$STACKS/$LP_ROW_ID/.last.log"; echo; fi
echo "--- containers:"; dc "$LP_ROW_ID" logs --tail 40 --no-color 2>&1 | tail -60
