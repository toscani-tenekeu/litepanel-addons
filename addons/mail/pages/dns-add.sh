#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
dns_ready || { echo "The DNS server addon is not installed here. Add these records where your domain's DNS is hosted." >&2; exit 1; }
dec=$(printf '%s' "$LP_ROW_ID" | tr -- '-_' '+/' | base64 -d 2>/dev/null) || { echo "Invalid record" >&2; exit 1; }
IFS='|' read -r t n d <<< "$dec"
owned_domain "$d" || { echo "That domain is not yours." >&2; exit 1; }
# Borrow the DNS addon's helpers (pdnsutil as the pdns user, version-aware names).
LP_SETTING_TTL=3600 . /var/lib/litepanel-addons/installed/dns/lib.sh
cd /
zone_exists "$d" || { echo "$d has no DNS zone on this server." >&2; exit 1; }
host=$(LP_SETTING_HOSTNAME="${LP_SETTING_HOSTNAME:-}" mailhost)
label="${n%.$d}"; [ "$n" = "$d" ] && label="@"
case "$t|$label" in
  "MX|@") pu replace-rrset "$d" "$(rname "$d" @)" MX 3600 "10 $host." >/dev/null ;;
  "TXT|@") pu replace-rrset "$d" "$(rname "$d" @)" TXT 3600 '"v=spf1 mx a ~all"' >/dev/null ;;
  "TXT|default._domainkey")
    v=$(tr -d '\n\t' < "$DKIM/keys/$d/default.txt" | grep -o '"[^"]*"' | tr -d '"\n ' )
    # Long DKIM keys are split in 255-character strings.
    parts=""; while [ -n "$v" ]; do parts="$parts\"${v:0:255}\" "; v=${v:255}; done
    pu replace-rrset "$d" "$(rname "$d" default._domainkey)" TXT 3600 "${parts% }" >/dev/null ;;
  "TXT|_dmarc") pu replace-rrset "$d" "$(rname "$d" _dmarc)" TXT 3600 '"v=DMARC1; p=quarantine"' >/dev/null ;;
  "CNAME|autoconfig"|"CNAME|autodiscover") pu replace-rrset "$d" "$(rname "$d" "$label")" CNAME 3600 "$host." >/dev/null ;;
  "SRV|_imaps._tcp") pu replace-rrset "$d" "$(rname "$d" _imaps._tcp)" SRV 3600 "0 1 993 $host." >/dev/null ;;
  "SRV|_submission._tcp") pu replace-rrset "$d" "$(rname "$d" _submission._tcp)" SRV 3600 "0 1 587 $host." >/dev/null ;;
  *) echo "Unknown record" >&2; exit 1 ;;
esac
pu rectify-zone "$d" >/dev/null 2>&1 || true
flush "$d"
echo "Added the $t record for $n."
