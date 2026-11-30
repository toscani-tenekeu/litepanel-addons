#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
case "$LP_EVENT_KIND" in
  domain|alias) if zone_exists "$LP_EVENT_DOMAIN"; then pu delete-zone "$LP_EVENT_DOMAIN" >/dev/null; flush "$LP_EVENT_DOMAIN"; fi ;;
  subdomain)
    z="$LP_EVENT_PARENT"; label="${LP_EVENT_DOMAIN%.$z}"
    if zone_exists "$z"; then
      for t in A AAAA CNAME; do pu delete-rrset "$z" "$(rname "$z" "$label")" "$t" >/dev/null 2>&1 || true; done
      flush "$z"
    fi
    ;;
esac
