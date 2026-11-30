#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
dec=$(printf '%s' "$LP_ROW_ID" | tr -- '-_' '+/' | base64 -d 2>/dev/null) || { echo "Invalid record" >&2; exit 1; }
IFS=$'\t' read -r z name type content <<< "$dec"
case " ${LP_DOMAINS:-} " in *" $z "*) ;; *) echo "That domain is not yours." >&2; exit 1 ;; esac
[ "$type" != SOA ] || { echo "The SOA record cannot be deleted." >&2; exit 1; }
if [ "$type" = NS ] && [ "$name" = "@" ]; then echo "The domain's own NS records cannot be deleted here." >&2; exit 1; fi
fq="$name"; [ "$name" = "@" ] && fq="$z" || fq="$name.$z"
# Keep the other values of the same name and type.
# Names may or may not end with a dot, depending on the PowerDNS version.
same='{ x=$1; sub(/\.$/, "", x) } x==n && $4==t'
mapfile -t rest < <(pu list-zone "$z" 2>/dev/null | awk -v n="$fq" -v t="$type" -F'\t' "$same {print \$5}" | grep -vxF -- "$content" || true)
ttl=$(pu list-zone "$z" 2>/dev/null | awk -v n="$fq" -v t="$type" -F'\t' "$same {print \$2; exit}")
if [ "${#rest[@]}" -eq 0 ]; then
  pu delete-rrset "$z" "$(rname "$z" "$name")" "$type" >/dev/null
else
  pu replace-rrset "$z" "$(rname "$z" "$name")" "$type" "${ttl:-3600}" "${rest[@]}" >/dev/null
fi
pu rectify-zone "$z" >/dev/null 2>&1 || true
flush "$z"
echo "Deleted the $type record."
