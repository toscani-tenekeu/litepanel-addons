#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
# One row per record. The row id is the record, base64url-encoded.
json_str() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
out="["; first=1
for z in $(my_zones); do
  while IFS=$'\t' read -r name ttl _class type content; do
    [ -n "${name:-}" ] || continue
    case "$type" in SOA) continue ;; esac
    short="${name%.}"; short="${short%$z}"; short="${short%.}"; [ -n "$short" ] || short="@"
    id=$(printf '%s\t%s\t%s\t%s' "$z" "$short" "$type" "$content" | base64 -w0 | tr '+/' '-_')
    deletable=true
    [ "$type" = NS ] && [ "$short" = "@" ] && deletable=false
    [ $first = 1 ] || out="$out,"; first=0
    out="$out{\"id\":\"$id\",\"name\":\"$(json_str "$short").$(json_str "$z")\",\"type\":\"$type\",\"content\":\"$(json_str "$content")\",\"ttl\":$ttl,\"deletable\":$deletable}"
  done < <(pu list-zone "$z" 2>/dev/null | grep -v '^\$ORIGIN' | sed 's/^\([^ \t]*\)[ \t]\+\([0-9]*\)[ \t]\+\(IN\)[ \t]\+\([A-Z0-9]*\)[ \t]\+/\1\t\2\t\3\t\4\t/')
done
echo "$out]" | sed 's/"@\./"/g'
