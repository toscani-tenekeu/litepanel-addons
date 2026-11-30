#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
z="$LP_INPUT_ZONE"; name="${LP_INPUT_NAME:-@}"; type="$LP_INPUT_TYPE"; content="$LP_INPUT_CONTENT"
ttl="${LP_INPUT_TTL:-3600}"; ttl=${ttl%.*}
case " ${LP_DOMAINS:-} " in *" $z "*) ;; *) echo "That domain is not yours." >&2; exit 1 ;; esac
zone_exists "$z" || { echo "$z has no DNS zone on this server." >&2; exit 1; }
name="${name%.}"; name="${name%.$z}"; [ "$name" = "$z" ] && name="@"
if [ "$name" != "@" ] && ! [[ "$name" =~ ^(\*\.)?[a-z0-9_]([a-z0-9_-]*[a-z0-9])?(\.[a-z0-9_]([a-z0-9_-]*[a-z0-9])?)*$ ]]; then
  echo "Name: use @, or letters, digits, - and _ (like www or mail)." >&2; exit 1
fi
host_ok() { [[ "$1" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+\.?$ ]]; }
case "$type" in
  A) valid_ip4 "$content" || { echo "A records need an IPv4 address, like 203.0.113.10." >&2; exit 1; } ;;
  AAAA) [[ "$content" =~ ^[0-9a-fA-F:]+$ && "$content" == *:* ]] || { echo "AAAA records need an IPv6 address." >&2; exit 1; } ;;
  CNAME) host_ok "$content" || { echo "CNAME records need a host name, like target.example.com." >&2; exit 1; }
         [ "$name" != "@" ] || { echo "The domain itself (@) cannot be a CNAME." >&2; exit 1; }
         content="${content%.}." ;;
  MX) [[ "$content" =~ ^[0-9]{1,5}\ +[a-z0-9.-]+$ ]] || { echo "MX records look like: 10 mail.example.com" >&2; exit 1; }
      content="${content%.}." ;;
  TXT) content="${content//\\/\\\\}"; content="\"${content//\"/\\\"}\"" ;;
  CAA) [[ "$content" =~ ^[0-9]{1,3}\ (issue|issuewild|iodef)\ \"[^\"]*\"$ ]] || { echo "CAA records look like: 0 issue \"letsencrypt.org\"" >&2; exit 1; } ;;
  SRV) [[ "$content" =~ ^[0-9]+\ [0-9]+\ [0-9]+\ [a-z0-9.-]+$ ]] || { echo "SRV records look like: 10 5 5060 sip.example.com" >&2; exit 1; }
       content="${content%.}." ;;
  *) echo "Unsupported record type." >&2; exit 1 ;;
esac
pu add-record "$z" "$(rname "$z" "$name")" "$type" "$ttl" "$content" >/dev/null
pu rectify-zone "$z" >/dev/null 2>&1 || true
flush "$z"
echo "Added $type record for $( [ "$name" = "@" ] && echo "$z" || echo "$name.$z" )."
