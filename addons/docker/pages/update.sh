#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"; valid_stack "$n" || { echo "Unknown stack" >&2; exit 1; }
: > "$STACKS/$n/.working"
background "lp-stack-$n" /bin/bash -c "cd / && docker compose -p 'lp-$n' --project-directory '$STACKS/$n' -f '$STACKS/$n/compose.yaml' pull --quiet > '$STACKS/$n/.last.log' 2>&1 && docker compose -p 'lp-$n' --project-directory '$STACKS/$n' -f '$STACKS/$n/compose.yaml' up -d >> '$STACKS/$n/.last.log' 2>&1; rm -f -- '$STACKS/$n/.working'"
echo "Updating $n in the background."
