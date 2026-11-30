#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
remove_pool "$LP_EVENT_USERNAME"
apply
