#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"; valid_stack "$n" || { echo "Unknown stack" >&2; exit 1; }
dc "$n" down 2>&1 | tail -3
find "$STACKS/$n" -mindepth 1 -delete; rmdir "$STACKS/$n"
echo "Deleted $n. Its volumes were kept (see \"Docker info\")."
