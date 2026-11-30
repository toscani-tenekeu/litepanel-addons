#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
docker image prune -af 2>&1 | tail -2
