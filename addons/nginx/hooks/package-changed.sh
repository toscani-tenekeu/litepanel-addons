#!/bin/bash
# A new package can lift the bandwidth block (or call for one): look again right away.
. "$LP_ADDON_DIR/lib.sh"
exec bash "$LP_ADDON_DIR/bandwidth.sh" check
