#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
U="$LP_USER"; d="$LP_INPUT_DOMAIN"; app="$LP_INPUT_APP"
case " $APPS_LIST " in *" $app "*) ;; *) echo "Unknown app." >&2; exit 1 ;; esac
root="/home/$U/sites/$d/public"
[ -d "$root" ] || { echo "$d has no website folder. Pick a domain or subdomain (not an alias), with the nginx addon on." >&2; exit 1; }
[ ! -f "$(reg_file "$U" "$d")" ] || { echo "An app is already installed on $d." >&2; exit 1; }
[ ! -f "/etc/nginx/litepanel/app/$d.conf" ] || { echo "$d runs a Node.js or Python app. Pick another domain." >&2; exit 1; }
# Only an empty folder, or the "is ready" placeholder.
others=$(find "$root" -mindepth 1 -maxdepth 1 ! -name index.html | head -1)
if [ -n "$others" ] || { [ -f "$root/index.html" ] && ! grep -q 'is ready' "$root/index.html"; }; then
  echo "The folder sites/$d/public isn't empty. Move or delete its files first." >&2; exit 1
fi
email="$LP_INPUT_ADMIN_EMAIL"
[[ "$email" =~ ^[^@\ ]+@[^@\ ]+\.[^@\ ]+$ ]] || { echo "Enter a valid admin email." >&2; exit 1; }
title="${LP_INPUT_TITLE:-My site}"
auser="${LP_INPUT_ADMIN_USER:-admin}"
apass="${LP_INPUT_ADMIN_PASSWORD:-}"; shown=0
# Strong enough for every app's own rules (length, upper, lower, digit).
if [ -z "$apass" ]; then apass="$(genpass 16)Aa1"; shown=1; fi
[ ${#apass} -ge 12 ] || { echo "Use an admin password of at least 12 characters." >&2; exit 1; }
scheme=$(site_scheme "$d")
if [ -f "$root/index.html" ]; then runuser -u "$U" -- rm -f -- "$root/index.html"; fi
DB=""; ADMIN_PATH=""; VERSION=""; EXTRA=""; done_ok=0
# Whatever stops the install (an error, a full disk), nothing half-installed stays behind.
cleanup() {
  [ "$done_ok" = 1 ] && return 0
  runuser -u "$U" -- find "$root" -mindepth 1 -delete 2>/dev/null || true
  if [ -n "$EXTRA" ] && [[ "$EXTRA" == "/home/$U/sites/$d/"* ]]; then runuser -u "$U" -- rm -rf -- "$EXTRA" 2>/dev/null || true; fi
  [ -n "$DB" ] && drop_db "$DB" || true
  if over_quota; then echo "This account ran out of disk space while installing $app. Free some space, or ask for a bigger package." >&2; fi
}
trap cleanup EXIT
fail() { echo "$1" >&2; exit 1; }
. "$LP_ADDON_DIR/installers/$(slug "$app").sh"
done_ok=1
install -d -m 700 "$REG"
printf 'app=%s\ndomain=%s\nurl=%s://%s/\ndb=%s\nadmin=%s\nversion=%s\nextra=%s\n' "$app" "$d" "$scheme" "$d" "$DB" "$ADMIN_PATH" "$VERSION" "$EXTRA" > "$(reg_file "$U" "$d")"
echo "$app $VERSION is installed on $scheme://$d/"
echo "Sign in at $scheme://$d/$ADMIN_PATH as $auser"
if [ "$shown" = 1 ]; then echo "Admin password: $apass   (shown only once)"; fi
