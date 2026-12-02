#!/bin/bash
# "Use Apache" (LP_ACTION=use-apache) and "Use nginx" for one website.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="${LP_ROW_ID:-}"
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your websites." >&2; exit 1 ;; esac
[ -f "$NGINX_DATA/sites/$d" ] || { echo "$d is not a website of this server." >&2; exit 1; }
owner=$(snippet_owner "$d")
if [ "${LP_ACTION:-}" = use-nginx ]; then
  [ "$owner" = apache ] || { echo "$d does not use Apache." >&2; exit 1; }
  release "$d"
  apache_reload || true
  echo "$d is served by nginx again."
  exit 0
fi
if [ -n "$owner" ] && [ "$owner" != apache ]; then
  echo "$d is already served by another engine or app (LiteSpeed, Node.js, Python or Ruby). Put it back on nginx there first." >&2; exit 1
fi
systemctl is-active -q "$SVC" || systemctl start "$SVC" || { echo "Apache is not running." >&2; exit 1; }
install -d -m 700 "$LP_DATA_DIR"; touch "$DOMAINS"
write_vhost "$d" "$u"
if ! apache_reload; then rm -f -- "${SITES:?}/${d:?}.conf"; echo "Apache refused this website's settings; nothing changed." >&2; exit 1; fi
forget "$d"; echo "$d $u" >> "$DOMAINS"
write_proxy "$d"
if ! nginx_render "$d"; then
  drop_files "$d"; forget "$d"
  nginx_render "$d" >/dev/null 2>&1 || true; apache_reload >/dev/null 2>&1 || true
  echo "nginx refused the change; $d is back on nginx." >&2; exit 1
fi
echo "$d is now served by Apache (.htaccess and mod_rewrite work). PHP still runs in your own PHP-FPM pool."
