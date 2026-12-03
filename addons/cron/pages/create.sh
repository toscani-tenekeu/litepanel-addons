#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
case "$LP_INPUT_EVERY" in
  "Every 5 minutes") s="*/5 * * * *" ;; "Every 15 minutes") s="*/15 * * * *" ;; "Every 30 minutes") s="*/30 * * * *" ;;
  "Every hour") s="0 * * * *" ;; "Every day") s="0 3 * * *" ;; "Every week") s="0 4 * * 0" ;; "Every month") s="0 5 1 * *" ;;
  Custom) s=$(printf '%s' "${LP_INPUT_SCHEDULE:-}" | tr -s ' ') ;;
  *) echo "Pick when to run." >&2; exit 1 ;;
esac
f='([0-9*]+([-/][0-9]+)?)(,[0-9]+([-/][0-9]+)?)*'
if ! [[ "$s" =~ ^$f\ $f\ $f\ $f\ $f$ ]]; then echo "The schedule needs 5 parts, like */10 * * * *" >&2; exit 1; fi
# Respect the shortest interval: the minute field may not run more often.
min=$(num "${LP_SETTING_MIN_MINUTES:-}" 5)
m=${s%% *}
if [ "$m" = "*" ]; then echo "Jobs can run at most every $min minutes." >&2; exit 1; fi
if [[ "$m" =~ ^\*/([0-9]+)$ ]] && [ "${BASH_REMATCH[1]}" -lt "$min" ]; then echo "Jobs can run at most every $min minutes." >&2; exit 1; fi
if [[ "$m" == *,* ]] && [ "$(echo "$m" | tr ',' '\n' | wc -l)" -gt $((60 / min)) ]; then echo "Jobs can run at most every $min minutes." >&2; exit 1; fi
cmd="$LP_INPUT_COMMAND"
case "$cmd" in *$'\n'*|*'%'*) echo "Commands can't contain new lines or %." >&2; exit 1 ;; esac
max=$(num "${LP_LIMIT_CRON_JOBS:-}" 0)   # the package's limit, if it has one
[ "$max" -gt 0 ] || max=$(num "${LP_SETTING_MAX_JOBS:-}" 10)
if [ "$(jobs_of "$LP_USER" | wc -l)" -ge "$max" ]; then echo "Your package allows $max cron jobs." >&2; exit 1; fi
[ -f "$CRON_ENV" ] || install_env
{ crontab -u "$LP_USER" -l 2>/dev/null || true; printf '%s %s\n' "$s" "$cmd"; } | with_env "$LP_USER" | crontab -u "$LP_USER" -
echo "Cron job added: $(describe "$s")."
