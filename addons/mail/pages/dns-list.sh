#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
host=$(mailhost); rows=()
# Ask this server's DNS (PowerDNS listens on the server's own address, not 127.0.0.1).
ns=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}')
doms=$( { awk -F'|' -v u="$LP_USER" '$2==u {split($1,a,"@"); print a[2]}' "$MB" "$FW"; } | sort -u)
for d in $doms; do
  dkim=""
  if [ -f "$DKIM/keys/$d/default.txt" ]; then
    dkim=$(tr -d '\n\t' < "$DKIM/keys/$d/default.txt" | grep -o '"[^"]*"' | tr -d '"\n '  | sed 's/;/; /g' | sed 's/ *$//')
  fi
  for rec in "MX|$d|10 $host" "TXT|$d|v=spf1 mx a ~all" "TXT|default._domainkey.$d|$dkim" "TXT|_dmarc.$d|v=DMARC1; p=quarantine" "CNAME|autoconfig.$d|$host" "CNAME|autodiscover.$d|$host" "SRV|_imaps._tcp.$d|0 1 993 $host" "SRV|_submission._tcp.$d|0 1 587 $host"; do
    IFS='|' read -r t n v <<< "$rec"
    [ -n "$v" ] || continue
    st="-"
    if command -v dig >/dev/null; then
      got=$(dig +short +time=2 +tries=1 @"${ns:-127.0.0.1}" "$n" "$t" 2>/dev/null | tr -d '"' | tr -d ' ' || true)
      want=$(printf '%s' "$v" | tr -d ' ')
      if printf '%s\n' "$got" | grep -qxF -- "$want" || printf '%s\n' "$got" | grep -qxF -- "${want}."; then st="Yes"; else st="No"; fi
    fi
    rows+=("{\"id\":\"$(printf '%s|%s|%s' "$t" "$n" "$d" | base64 -w0 | tr '+/' '-_')\",\"domain\":\"$d\",\"type\":\"$t\",\"name\":\"$n\",\"value\":\"$(json "$v")\",\"status\":\"$st\",\"deletable\":false}")
  done
done
(IFS=,; echo "[${rows[*]}]")
