#!/bin/bash
# The server's hostname changed: zones that name the old hostname as their
# name server (NS and SOA) now name the new one. Not needed when the
# "Primary name server" setting is set, since zones then use that.
. "$LP_ADDON_DIR/lib.sh"
[ -z "${LP_SETTING_NS1:-}" ] || exit 0
old="${LP_EVENT_PREVIOUS%.}"; new="$(ns1)"
[ -n "$old" ] && [ "$old" != "$new" ] || exit 0
write_conf
systemctl reload pdns >/dev/null 2>&1 || systemctl restart pdns
n=0
for z in $(pu list-all-zones 2>/dev/null); do
  apex="$(rname "$z" @)"
  # Names in this listing come with or without the final dot, depending on the PowerDNS version.
  list=$(pu list-zone "$z" 2>/dev/null | awk -v n="$z" '{sub(/\.$/, "", $1)} $1 == n')
  ns=$(echo "$list" | awk '$4 == "NS" {sub(/\.$/, "", $5); print $5}')
  case " $(echo $ns) " in *" $old "*) ;; *) continue ;; esac
  set --
  for h in $ns; do if [ "$h" = "$old" ]; then set -- "$@" "$new."; else set -- "$@" "$h."; fi; done
  pu replace-rrset "$z" "$apex" NS "$(ttl)" "$@" >/dev/null
  soa=$(echo "$list" | awk '$4 == "SOA" {$1 = $2 = $3 = $4 = ""; sub(/^ +/, ""); print}')
  if [ "${soa%% *}" = "$old" ] || [ "${soa%% *}" = "$old." ]; then
    pu replace-rrset "$z" "$apex" SOA "$(ttl)" "$new. ${soa#* }" >/dev/null
  fi
  pu increase-serial "$z" >/dev/null 2>&1 || true
  flush "$z"
  n=$((n + 1))
done
echo "Name server changed from $old to $new in $n zone(s)."
check_ns1
