#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
case "$LP_EVENT_KIND" in
  domain|alias) make_zone "$LP_EVENT_DOMAIN" ;;
  subdomain)
    z="$LP_EVENT_PARENT"; label="${LP_EVENT_DOMAIN%.$z}"
    if zone_exists "$z"; then
      ip4=$(ipv4)
      if valid_ip4 "$ip4"; then pu add-record "$z" "$(rname "$z" "$label")" A "$(ttl)" "$ip4" >/dev/null; fi
      if [ -n "${LP_SETTING_IPV6:-}" ]; then pu add-record "$z" "$(rname "$z" "$label")" AAAA "$(ttl)" "$LP_SETTING_IPV6" >/dev/null; fi
      pu rectify-zone "$z" >/dev/null 2>&1 || true
      flush "$z"
      echo "Added $LP_EVENT_DOMAIN to $z"
    fi
    ;;
esac
