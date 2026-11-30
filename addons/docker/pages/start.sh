#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
valid_stack "$LP_ROW_ID" || { echo "Unknown stack" >&2; exit 1; }
dc "$LP_ROW_ID" up -d 2>&1 | tail -5
