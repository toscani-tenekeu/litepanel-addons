#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rm -rf -- "${CACHE:?}"
echo "Statistics removed. Reports already saved in accounts' stats folders stay."
