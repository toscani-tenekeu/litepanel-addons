#!/bin/bash
# Changes the folder a website serves (LP_ACTION=root), or puts the default back (LP_ACTION=default).
. "$LP_ADDON_DIR/lib.sh"
install -d -m 700 "$DOCROOT" "$SPA"
d="${LP_ROW_ID:-}"
[[ "$d" =~ ^[a-z0-9.-]+$ ]] && owns_site "$LP_USER" "$d" || { echo "Pick one of your websites." >&2; exit 1; }
[ -f "$SNIP/app/$d.conf" ] && { echo "An app or another web engine serves this website, so its document root is not used." >&2; exit 1; }
if [ "${LP_ACTION:-}" = default ]; then c=public
else
  case "${LP_INPUT_FOLDER:-public}" in
    "Other folder") c="${LP_INPUT_OTHER:-}" ;;
    *) c="${LP_INPUT_FOLDER%% *}" ;;
  esac
fi
c="${c#./}"; c="${c%/}"
[ -n "$c" ] || { echo "Type the folder, like public/web or ~/apps/shop/public." >&2; exit 1; }
r=$(resolve_root "$LP_USER" "$d" "$c") || {
  echo "Pick a folder inside your home, like public/dist or ~/apps/shop/public: letters, digits, . _ - and /, no .., not a hidden folder, not mail, tmp or logs." >&2; exit 1; }
old=$(cat "$DOCROOT/$d" 2>/dev/null || true)
if [ "$r" = "$(default_root "$LP_USER" "$d")" ]; then rm -f -- "${DOCROOT:?}/$d"; else printf '%s\n' "$c" > "$DOCROOT/$d"; chmod 600 "$DOCROOT/$d"; fi
render "$d"
if ! apply 2>/tmp/lp-nginx-err.$$; then
  if [ -n "$old" ]; then printf '%s\n' "$old" > "$DOCROOT/$d"; else rm -f -- "${DOCROOT:?}/$d"; fi
  render "$d"; apply >/dev/null 2>&1 || true
  echo "nginx refused this: $(tail -2 /tmp/lp-nginx-err.$$)" >&2; rm -f /tmp/lp-nginx-err.$$; exit 1
fi
rm -f /tmp/lp-nginx-err.$$
echo "$d now serves the folder $(root_label "$LP_USER" "$d")."
[ -d "$r" ] || echo "The folder doesn't exist yet: create it, or build your app into it."
case "$c" in */public) [ -f "${r%/public}/artisan" ] && echo "Laravel: .env, vendor and storage stay outside the web root." ;; esac
exit 0
