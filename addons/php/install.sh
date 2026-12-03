#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"

if [ "$LP_FAMILY" = rhel ]; then
  # AlmaLinux/Rocky 9 default to PHP 8.0 (end of life): use the newest module stream.
  if ! rpm -q php-fpm >/dev/null 2>&1 && dnf -q module list php >/dev/null 2>&1; then
    for v in 8.4 8.3 8.2 8.1; do
      if dnf -q module list php 2>/dev/null | grep -qE "^php +$v "; then
        dnf -y -q module reset php >/dev/null 2>&1 || true
        dnf -y -q module enable "php:$v" >/dev/null && break
      fi
    done
  fi
  dnf install -y -q php-fpm php-cli php-mysqlnd php-gd php-mbstring php-xml php-intl php-opcache php-pdo php-process php-pgsql php-bcmath >/dev/null
  # SELinux: PHP sites that call other servers (updates, APIs, SMTP) need these.
  if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then
    setsebool -P httpd_can_network_connect 1 2>/dev/null || true
    setsebool -P httpd_can_sendmail 1 2>/dev/null || true
  fi
else
  apt-get update -qq
  apt-get install -y -qq php-fpm php-cli php-mysql php-curl php-gd php-mbstring php-xml php-zip php-intl >/dev/null
fi
detect
install -d -m 755 "$SNIP" "$SNIP/by-domain"

# The stock pool keeps no workers waiting either.
for f in "$POOLD/www.conf"; do
  if [ -f "$f" ]; then sed -i 's/^pm = dynamic/pm = ondemand/' "$f"; fi
done

for u in $(members); do write_pool "$u"; done
systemctl enable "$SVC" >/dev/null 2>&1
$FPM -t 2>&1 | tail -1
systemctl restart "$SVC"
nginx -t 2>/dev/null && systemctl reload nginx
install_cli_tools
sync_path
echo "PHP $(php -r 'echo PHP_VERSION;') is ready. Pools: $(members | wc -l)."
