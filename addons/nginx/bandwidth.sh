#!/bin/bash
# Bandwidth limit of the accounts' packages (nginx addon).
#   bandwidth.sh check          block accounts over their limit, lift the ones that no longer are (timer, every 10 minutes)
#   bandwidth.sh block <user>   block one account now (the core's account.bandwidth_exceeded event)
#   bandwidth.sh lift <user|all> lift by hand until the month ends
#   bandwidth.sh list           who is blocked
# Reads the panel's own traffic records (read-only), so a monthly reset, a package change and a raised
# limit all lift the block on the next check. Needs LP_ADDON_DIR, LP_DATA_DIR and LP_FAMILY.
. "$LP_ADDON_DIR/lib.sh"
DB=${LP_PANEL_DB:-/var/lib/litepanel/panel.db}
BW="$LP_DATA_DIR/bandwidth"
ALLOW="$BW/allow"       # usernames the admin lets through (setting)
LIFTED="$BW/lifted"     # lifted/<user>: the month the admin lifted the block by hand
month=$(date -u +%Y-%m)
install -d -m 700 "$BW" "$BWBLOCK" "$LIFTED"

valid_user() { [[ "${1:-}" =~ ^[a-z][a-z0-9]{2,15}$ ]]; }
allowed() { # user
  grep -qxF "$1" "$ALLOW" 2>/dev/null && return 0
  [ "$(cat "$LIFTED/$1" 2>/dev/null)" = "$month" ]
}

# Accounts whose traffic this month reached their package's limit (0 = unlimited): the same rule as
# the core's account.bandwidth_exceeded event, so this check never lifts a block the event put.
over_accounts() {
  [ -r "$DB" ] || return 0
  command -v sqlite3 >/dev/null || return 0
  sqlite3 -readonly -cmd '.timeout 5000' "$DB" "SELECT u.username FROM users u JOIN packages p ON p.id = u.package_id
    JOIN traffic t ON t.user_id = u.id AND t.month = '$month'
    WHERE u.system_user = 1 AND p.bandwidth_mb > 0 AND t.bytes >= p.bandwidth_mb * 1048576;" 2>/dev/null || true
}

redraw() { # users...
  local u d
  [ $# -gt 0 ] || return 0
  for u in "$@"; do for d in $(sites_of "$u"); do render "$d"; done; done
  apply
}

# Marks one account blocked for this month; true when it was not blocked yet (it needs a redraw).
block_user() { # user
  valid_user "$1" || return 1
  [ -e "$BW/off" ] && return 1
  allowed "$1" && return 1
  [ -e "$BWBLOCK/$1" ] && return 1
  echo "$month" > "$BWBLOCK/$1"
}

# The core's event: block at once, without waiting for the timer.
block() { # user
  valid_user "${1:-}" || { echo "Give an account name." >&2; return 1; }
  if block_user "$1"; then redraw "$1"; echo "Blocked: $1 (bandwidth limit reached for $month)."
  elif [ -e "$BWBLOCK/$1" ]; then echo "$1 is already blocked."
  else echo "$1 is not blocked: blocking is off, or the account is let through this month."; fi
}

check() {
  local over u f changed=()
  over=$(over_accounts)
  [ -e "$BW/off" ] && over=''
  for u in $over; do
    block_user "$u" && changed+=("$u")
  done
  for f in "$BWBLOCK"/*; do
    [ -e "$f" ] || continue
    u=$(basename "$f")
    if allowed "$u" || ! printf '%s\n' "$over" | grep -qxF "$u"; then rm -f -- "${BWBLOCK:?}/$u"; changed+=("$u"); fi
  done
  # Manual lifts of a past month are forgotten.
  for f in "$LIFTED"/*; do [ -e "$f" ] && [ "$(cat "$f")" != "$month" ] && rm -f -- "$f"; done
  redraw "${changed[@]}"
  [ ${#changed[@]} -eq 0 ] || echo "Changed: ${changed[*]}"
  return 0
}

lift() { # user | all
  local u f users=()
  if [ "${1:-}" = all ]; then for f in "$BWBLOCK"/*; do [ -e "$f" ] && users+=("$(basename "$f")"); done
  else valid_user "${1:-}" || { echo "Give an account name." >&2; return 1; }; users=("$1"); fi
  for u in "${users[@]}"; do
    echo "$month" > "$LIFTED/$u"; rm -f -- "${BWBLOCK:?}/$u"
  done
  redraw "${users[@]}"
  echo "Lifted for this month: ${users[*]:-nobody}"
}

list() {
  local f any=0
  for f in "$BWBLOCK"/*; do [ -e "$f" ] || continue; any=1; echo "$(basename "$f")  blocked since $(cat "$f")"; done
  [ $any = 1 ] || echo "No account is blocked."
}

case "${1:-}" in
  check) check ;;
  block) block "${2:-}" ;;
  lift) lift "${2:-}" ;;
  list) list ;;
  *) echo "usage: bandwidth.sh check | block <user> | lift <user|all> | list" >&2; exit 2 ;;
esac
