#!/bin/bash
# Moves one website to LiteSpeed or back to nginx (LP_ACTION: use-litespeed | use-nginx).
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$LP_ROW_ID"
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your websites." >&2; exit 1 ;; esac
[ -f "$NGINX_DATA/sites/$d" ] || { echo "Pick one of your websites." >&2; exit 1; }
if [ "$LP_ACTION" = use-litespeed ]; then
  if [ -f "$SNIPAPP/$d.conf" ] && ! ours "$d"; then
    echo "$d runs an app (Node.js, Python or Ruby). Remove the app first." >&2; exit 1
  fi
  echo "$u" > "$REG/$d"
  write_proxy "$d"
  if ! rebuild || ! nginx_render "$d"; then
    release "$d"; rebuild >/dev/null 2>&1 || true; nginx_render "$d" >/dev/null 2>&1 || true
    echo "The change was undone because LiteSpeed or nginx refused it." >&2; exit 1
  fi
  echo "$d is now served by LiteSpeed (PHP $(php_for "$d" "$u"))."
else
  if ! ours "$d" && [ ! -f "$REG/$d" ]; then echo "$d already uses nginx."; exit 0; fi
  release "$d"
  nginx_render "$d" || { echo "nginx refused the change." >&2; exit 1; }
  rebuild || true
  echo "$d is now served by nginx."
fi
