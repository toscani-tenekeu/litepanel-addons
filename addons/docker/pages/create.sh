#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_INPUT_NAME"
[[ "$n" =~ ^[a-z0-9][a-z0-9_-]{0,39}$ ]] || { echo "Use lowercase letters, digits, - and _ for the name." >&2; exit 1; }
[ ! -e "$STACKS/$n" ] || { echo "A stack named $n already exists." >&2; exit 1; }
install -d -m 700 "$STACKS/$n"
printf '%s\n' "$LP_INPUT_COMPOSE" > "$STACKS/$n/compose.yaml"
chmod 600 "$STACKS/$n/compose.yaml"
if ! out=$(dc "$n" config -q 2>&1); then
  find "$STACKS/$n" -mindepth 1 -delete; rmdir "$STACKS/$n"
  echo "The compose file isn't valid: $out" >&2; exit 1
fi
: > "$STACKS/$n/.working"
background "lp-stack-$n" /bin/bash -c "cd / && docker compose -p 'lp-$n' --project-directory '$STACKS/$n' -f '$STACKS/$n/compose.yaml' up -d --quiet-pull > '$STACKS/$n/.last.log' 2>&1; rm -f -- '$STACKS/$n/.working'"
echo "Stack $n is starting (images download first). Refresh in a minute."
