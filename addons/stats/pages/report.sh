#!/bin/bash
# A full report (GoAccess) of the last 30 days, saved in the account's stats folder.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$LP_ROW_ID"
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your websites." >&2; exit 1 ;; esac
[[ "$d" =~ ^[a-z0-9.-]+$ ]] || exit 1
if ! command -v goaccess >/dev/null; then
  if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q epel-release >/dev/null 2>&1 || true; dnf install -y -q goaccess >/dev/null
  else DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq goaccess >/dev/null 2>&1; fi
fi
command -v goaccess >/dev/null || { echo "GoAccess could not be installed." >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf -- "${tmp:?}"' EXIT
find "$LOGS" -maxdepth 1 -name "$d.access.log*" -mtime -31 -print0 | while IFS= read -r -d '' f; do
  case "$f" in *.gz) zcat -- "$f" ;; *) cat -- "$f" ;; esac
done > "$tmp/all.log"
[ -s "$tmp/all.log" ] || { echo "No visits recorded for $d yet." >&2; exit 1; }
goaccess "$tmp/all.log" --log-format=COMBINED --ignore-crawlers --no-progress --html-report-title="$d" -o "$tmp/report.html" >/dev/null 2>&1 \
  || { echo "The report could not be made." >&2; exit 1; }
# Written by the account itself; root only hands it the report.
runuser -u "$u" -- sh -c 'cd / && umask 077 && mkdir -p -- "$1" && rm -f -- "$1/$2.html" && cat > "$1/$2.html" && chmod 600 -- "$1/$2.html"' sh "/home/$u/stats" "$d" < "$tmp/report.html" \
  || { echo "The report could not be saved in your stats folder." >&2; exit 1; }
echo "Report saved in stats/$d.html (last 30 days)."
echo "Open it from Files: download it and open it in your browser."
