#!/bin/bash
# Single-page app mode on (LP_ACTION=spa-on) or off (spa-off): unknown paths get /index.html.
. "$LP_ADDON_DIR/lib.sh"
install -d -m 700 "$SPA"
d="${LP_ROW_ID:-}"
[[ "$d" =~ ^[a-z0-9.-]+$ ]] && owns_site "$LP_USER" "$d" || { echo "Pick one of your websites." >&2; exit 1; }
[ -f "$SNIP/app/$d.conf" ] && { echo "An app or another web engine serves this website, so this setting is not used." >&2; exit 1; }
case "${LP_ACTION:-}" in
  spa-on) : > "$SPA/$d"; msg="Single-page app on for $d: unknown paths show /index.html." ;;
  spa-off) rm -f -- "${SPA:?}/$d"; msg="Single-page app off for $d." ;;
  *) echo "Unknown action." >&2; exit 1 ;;
esac
render "$d"
if ! apply 2>/tmp/lp-nginx-err.$$; then
  if [ "$LP_ACTION" = spa-on ]; then rm -f -- "${SPA:?}/$d"; else : > "$SPA/$d"; fi
  render "$d"; apply >/dev/null 2>&1 || true
  echo "nginx refused this: $(tail -2 /tmp/lp-nginx-err.$$)" >&2; rm -f /tmp/lp-nginx-err.$$; exit 1
fi
rm -f /tmp/lp-nginx-err.$$
echo "$msg"
