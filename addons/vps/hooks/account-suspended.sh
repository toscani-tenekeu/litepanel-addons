#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for ct in $(of_user "$LP_EVENT_USERNAME"); do incus stop "$ct" --force 2>/dev/null || true; done
