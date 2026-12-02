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
