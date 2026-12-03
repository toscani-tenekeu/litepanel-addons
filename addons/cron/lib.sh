# Shared by the cron addon scripts.
set -euo pipefail
cron_svc() { if [ "$LP_FAMILY" = rhel ]; then echo crond; else echo cron; fi; }
num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
jobs_of() { crontab -u "$1" -l 2>/dev/null | grep -vE '^\s*(#|$|[A-Za-z_]+=)' || true; }
b64() { printf '%s' "$1" | base64 -w0 | tr '+/' '-_'; }
unb64() { printf '%s' "$1" | tr -- '-_' '+/' | base64 -d 2>/dev/null; }
describe() { # 5 fields
  case "$1" in
    "*/5 * * * *") echo "Every 5 minutes" ;; "*/15 * * * *") echo "Every 15 minutes" ;; "*/30 * * * *") echo "Every 30 minutes" ;;
    "0 * * * *") echo "Every hour" ;; "0 3 * * *") echo "Every day at 03:00" ;; "0 4 * * 0") echo "Every Sunday at 04:00" ;;
    "0 5 1 * *") echo "Monthly, the 1st at 05:00" ;; *) echo "Custom" ;;
  esac
}
# A paused job stays in the crontab as a comment with this prefix.
PAUSED='#lp-paused '
# Every job of an account, active or paused: "active<TAB>line" or "paused<TAB>line".
jobs_all() {
  local l
  while IFS= read -r l; do
    case "$l" in
      "$PAUSED"*) printf 'paused\t%s\n' "${l#"$PAUSED"}" ;;
      ''|'#'*|[A-Za-z_]*=*) ;;
      *) printf 'active\t%s\n' "$l" ;;
    esac
  done < <(crontab -u "$1" -l 2>/dev/null || true)
}
# Replaces the first line equal to $2 by $3 (reads the crontab on stdin).
swap_line() { L="$1" N="$2" awk 'BEGIN{l=ENVIRON["L"]; n=ENVIRON["N"]; done=0} !done && $0==l {print n; done=1; next} {print}'; }
# Jobs run with bash and the account's PATH: SHELL, BASH_ENV (env.sh) and PATH head every account's
# crontab. PATH comes from /etc/litepanel/path/<user> (Account tools addon), only root can read it.
CRON_ENV=/usr/local/lib/litepanel-cron/env.sh
account_path() { # user
  local f="/etc/litepanel/path/$1" p=""
  if [ -f "$f" ] && [ ! -L "$f" ] && [ "$(stat -c %u "$f")" = 0 ]; then p=$(head -c 4000 "$f" | head -1); fi
  [[ "$p" =~ ^/[A-Za-z0-9._/:-]*$ ]] || p=""
  echo "${p:+$p:}/usr/local/bin:/usr/bin:/bin"
}
with_env() { # user; crontab on stdin -> the same, headed by SHELL, BASH_ENV and PATH
  printf 'SHELL=/bin/bash\nBASH_ENV=%s\nPATH=%s\n' "$CRON_ENV" "$(account_path "$1")"
  grep -vE '^(SHELL|BASH_ENV|PATH)=' || true
}
install_env() { install -d -m 755 /usr/local/lib/litepanel-cron; install -m 644 "$LP_ADDON_DIR/env.sh" "$CRON_ENV"; }
