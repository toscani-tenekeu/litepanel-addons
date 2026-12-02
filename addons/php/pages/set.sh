#!/bin/bash
# Moves one website to another PHP version.
. "$LP_ADDON_DIR/lib.sh"
detect
u="$LP_USER"; d="$LP_ROW_ID"; choice="${LP_INPUT_VERSION:-}"
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your websites." >&2; exit 1 ;; esac
sys=$(system_version)
v="${choice#PHP }"; v="${v%% *}"
[ "$choice" = "Server default" ] && v="$sys"
valid_v "$v" || { echo "Pick a PHP version." >&2; exit 1; }
if [ "$v" != "$sys" ]; then
  case " $(offered) " in *" $v "*) ;; *) echo "PHP $v is not offered on this server. Choose one of: $sys $(offered)" >&2; exit 1 ;; esac
fi
install -d -m 700 "$(dirname "$DOMV")"; touch "$DOMV"
old=$(domain_version "$d")
awk -v d="$d" '$1 != d' "$DOMV" > "$DOMV.new" && mv -f "$DOMV.new" "$DOMV"
if [ "$v" = "$sys" ]; then
  rm -f -- "$SNIP/by-domain/$d"
else
  install_version "$v" || exit 1
  echo "$d $u $v" >> "$DOMV"
  install -d -m 755 "$SNIP/by-domain"
  echo "$u-$v" > "$SNIP/by-domain/$d"
fi
sync_user_versions "$u"
if ! apply || ! nginx_render "$d"; then
  # Put the old choice back.
  awk -v d="$d" '$1 != d' "$DOMV" > "$DOMV.new" && mv -f "$DOMV.new" "$DOMV"
  if [ -n "$old" ]; then echo "$d $u $old" >> "$DOMV"; echo "$u-$old" > "$SNIP/by-domain/$d"; else rm -f -- "$SNIP/by-domain/$d"; fi
  sync_user_versions "$u"; apply >/dev/null 2>&1 || true; nginx_render "$d" >/dev/null 2>&1 || true
  sync_path "$u"
  echo "The change was undone because PHP or nginx refused it." >&2; exit 1
fi
sync_path "$u"
# A site on LiteSpeed follows the choice (its lsphp version is part of the LiteSpeed addon's config).
[ -f /var/lib/litepanel-addons/installed/litespeed/sync.sh ] && [ -f "/var/lib/litepanel-addons/data/litespeed/sites/$d" ] && LP_ADDON_DIR=/var/lib/litepanel-addons/installed/litespeed LP_DATA_DIR=/var/lib/litepanel-addons/data/litespeed bash /var/lib/litepanel-addons/installed/litespeed/sync.sh >/dev/null 2>&1 || true
echo "$d now runs PHP $v."
[ "$v" != "$sys" ] && echo "Check your site: some apps need updates for another PHP version."
exit 0
