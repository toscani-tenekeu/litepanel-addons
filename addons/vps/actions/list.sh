#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
incus list --format json | jq -r '.[] | "\(.name)\t\(.status)\towner=\(.config["user.litepanel.owner"] // "-")\tssh=\(.config["user.litepanel.sshport"] // "-")\t\(.config["limits.cpu"] // "")cpu \(.config["limits.memory"] // "")"' | column -t -s $'\t' || echo "No containers."
echo; incus storage info default 2>/dev/null | grep -E 'space used|total space' || true
