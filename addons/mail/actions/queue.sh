#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
postqueue -p | tail -30
