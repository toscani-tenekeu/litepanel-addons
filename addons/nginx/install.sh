#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"

if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q nginx >/dev/null
  if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then
    setsebool -P httpd_enable_homedirs 1 || true
  fi
else
  apt-get update -qq
  apt-get install -y -qq nginx >/dev/null
fi

ensure_dirs
write_global

# Catch up with domains that existed before this addon.
while read -r name kind parent user status; do
  [ -n "${name:-}" ] || continue
  if [ "$kind" = alias ]; then
    install -d -m 700 "$ALIASES/$parent"; : > "$ALIASES/$parent/$name"
  else
    echo "$user $kind" > "$REG/$name"; make_site_dir "$name" "$user" "$kind"
  fi
  if [ "$status" = suspended ]; then : > "$SUSP/$user"; fi
done < <(litepanel domains)
for f in "$REG"/*; do if [ -e "$f" ]; then render "$(basename "$f")"; fi; done

systemctl enable nginx >/dev/null 2>&1
setup_bandwidth
nginx -t 2>&1 | tail -1
systemctl restart nginx
echo "nginx is running. $(ls "$REG" | wc -l) site(s)."
