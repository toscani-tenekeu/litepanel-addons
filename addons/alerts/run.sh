#!/bin/bash
# One check: run.sh [--test]. Sends an alert when a problem starts and when it ends.
set -uo pipefail
cd /
. /etc/litepanel/alerts.conf
STATE="$DATA/state"; LOG="$DATA/alerts.log"
host=$(hostname -f 2>/dev/null || hostname)

send() { # subject text
  local subject="[$host] $1" text="$2"
  echo "$(date '+%F %T') $1: $text" >> "$LOG"
  if [ -n "$EMAIL" ] && command -v sendmail >/dev/null; then
    printf 'To: %s\nSubject: %s\nContent-Type: text/plain; charset=utf-8\n\n%s\n' "$EMAIL" "$subject" "$text" | sendmail -t || true
  fi
  if [ -n "$TG_TOKEN" ] && [ -n "$TG_CHAT" ]; then
    curl -s --max-time 15 "https://api.telegram.org/bot$TG_TOKEN/sendMessage" --data-urlencode "chat_id=$TG_CHAT" --data-urlencode "text=$subject
$text" >/dev/null || true
  fi
  if [[ "$WEBHOOK" == https://* ]]; then
    curl -s --max-time 15 -H 'Content-Type: application/json' -d "$(printf '{"host":"%s","title":"%s","text":"%s"}' "$host" "$1" "$text" | tr '\n' ' ')" "$WEBHOOK" >/dev/null || true
  fi
}

# Problems found now: one line per problem, "key|text".
problems() {
  df -P -x tmpfs -x devtmpfs -x squashfs -x overlay 2>/dev/null | awk -v max="$DISK_PCT" 'NR>1 {p=$5; sub("%","",p); if (p+0 > max) print "disk" $6 "|Disk " $6 " is " p "% full"}'
  awk -v max="$RAM_PCT" '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} END {u=int((t-a)*100/t); if (u > max) print "ram|Memory is " u "% used"}' /proc/meminfo
  awk -v cpus="$(nproc)" -v max="$LOAD_PER_CPU" '{ if ($2/cpus > max) printf "load|Load is %s on %d CPU(s)\n", $2, cpus }' /proc/loadavg
  # Services of installed addons, and litePanel itself.
  for u in litepanel.service litepanel-agent.service $(grep -ho '"[a-z0-9@._-]*\.service"' /var/lib/litepanel-addons/installed/*/addon.toml 2>/dev/null | tr -d '"' | sort -u); do
    systemctl list-unit-files "$u" >/dev/null 2>&1 || continue
    if [ "$(systemctl is-enabled "$u" 2>/dev/null)" = enabled ] && ! systemctl is-active --quiet "$u"; then echo "svc-$u|Service $u is not running"; fi
  done
  # Certificates managed by litePanel.
  local limit=$(( $(date +%s) + CERT_DAYS * 86400 ))
  for c in /var/lib/litepanel-addons/data/*/certs/*/fullchain.pem /var/lib/litepanel/tls/cert.pem; do
    [ -f "$c" ] || continue
    end=$(openssl x509 -enddate -noout -in "$c" 2>/dev/null | cut -d= -f2) || continue
    [ -n "$end" ] || continue
    if [ "$(date -d "$end" +%s)" -lt "$limit" ]; then
      n=$(openssl x509 -subject -noout -in "$c" | sed 's/.*CN *= *//')
      echo "cert-$n|The certificate for $n expires on $(date -d "$end" +%F)"
    fi
  done
}

if [ "${1:-}" = "--test" ]; then send "Test alert" "Alerts from litePanel work."; echo "Test alert sent."; exit 0; fi
mkdir -p "$STATE"
now=$(problems)
# New problems.
while IFS='|' read -r key text; do
  [ -n "${key:-}" ] || continue
  f="$STATE/$(printf '%s' "$key" | tr '/' '_')"
  if [ ! -e "$f" ]; then printf '%s' "$text" > "$f"; send "Problem" "$text"; fi
done <<< "$now"
# Problems that went away.
for f in "$STATE"/*; do
  [ -e "$f" ] || continue
  key=$(basename "$f")
  if ! printf '%s\n' "$now" | cut -d'|' -f1 | tr '/' '_' | grep -qx -- "$key"; then
    send "Resolved" "$(cat "$f") (resolved)"; rm -f -- "$f"
  fi
done
[ "${1:-}" = "--print" ] && { if [ -n "$now" ]; then printf '%s\n' "$now" | cut -d'|' -f2; else echo "All good."; fi; }
exit 0
