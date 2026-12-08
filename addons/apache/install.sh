#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
p=$(port)
install -d -m 700 "$LP_DATA_DIR"
if [ -s "$LP_DATA_DIR/port" ]; then p=$(cat "$LP_DATA_DIR/port"); fi
if ss -ltnH 2>/dev/null | awk '{print $4}' | grep -qE "[:.]$p\$" && ! systemctl is-active -q "$SVC" 2>/dev/null; then
  echo "Port $p is already used on this server. Pick another one in the settings." >&2; exit 1
fi
echo "$p" > "$LP_DATA_DIR/port"; touch "$DOMAINS"; chmod 600 "$DOMAINS"

if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q httpd >/dev/null
  # httpd.conf listens on port 80, which nginx owns: Apache only listens where litepanel.conf says.
  sed -i 's/^Listen 80$/# Listen 80 (litePanel: nginx keeps port 80)/' /etc/httpd/conf/httpd.conf
  [ -f /etc/httpd/conf.d/ssl.conf ] && sed -i 's/^Listen 443 https$/# Listen 443 https (litePanel: nginx keeps port 443)/' /etc/httpd/conf.d/ssl.conf
  # Modules an .htaccess rewrite rule could hand a request to, and that no website here needs: the proxies
  # other than FastCGI (fetching pages from services of this server), Lua (runs code as the web server,
  # which can enter every home), and the status and info pages (requests and settings of all websites).
  for f in /etc/httpd/conf.modules.d/*.conf; do
    sed -i -E '/^LoadModule (proxy_module|proxy_fcgi_module) /! s/^(LoadModule (proxy_[a-z0-9_]+|lua|status|info)_module .*)$/# \1  (litePanel: not needed)/' "$f"
  done
  if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then
    command -v semanage >/dev/null 2>&1 || dnf install -y -q policycoreutils-python-utils >/dev/null 2>&1 || true
    semanage port -a -t http_port_t -p tcp "$p" 2>/dev/null || semanage port -m -t http_port_t -p tcp "$p" 2>/dev/null || true
    setsebool -P httpd_can_network_connect 1 2>/dev/null || true
  fi
else
  # The package starts Apache on port 80 when it installs: keep it from starting until it is set up.
  printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d; chmod 755 /usr/sbin/policy-rc.d
  trap 'rm -f /usr/sbin/policy-rc.d' EXIT
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get -o DPkg::Lock::Timeout=300 install -y -qq apache2 >/dev/null
  rm -f /usr/sbin/policy-rc.d; trap - EXIT
  a2dissite -q 000-default default-ssl >/dev/null 2>&1 || true
  a2disconf -q other-vhosts-access-log serve-cgi-bin localized-error-pages >/dev/null 2>&1 || true
  # Not needed, and an .htaccess rewrite rule could hand requests to them (see the AlmaLinux part above).
  for m in status info lua autoindex negotiation cgi cgid proxy_http proxy_http2 proxy_ajp proxy_balancer proxy_connect proxy_ftp proxy_scgi proxy_uwsgi proxy_wstunnel proxy_fdpass proxy_express proxy_hcheck; do
    a2dismod -q -f "$m" >/dev/null 2>&1 || true
  done
  a2dismod -q -f mpm_prefork mpm_worker >/dev/null 2>&1 || true
  a2enmod -q mpm_event rewrite headers remoteip proxy proxy_fcgi setenvif expires >/dev/null 2>&1
fi
write_global
# An upgrade brings new settings for the websites already on Apache: draw them again.
redraw_all
[ "$LP_FAMILY" = rhel ] || a2enconf -q litepanel >/dev/null
apache_test
systemctl enable "$SVC" >/dev/null 2>&1
systemctl restart "$SVC"
for _ in 1 2 3 4 5; do ss -ltnH | grep -q "127.0.0.1:$p " && break; sleep 1; done
ss -ltnH | grep -q "127.0.0.1:$p " || { echo "Apache did not start on 127.0.0.1:$p." >&2; exit 1; }
echo "Apache is ready on 127.0.0.1:$p. Choose Apache for a domain on the Apache page; nginx keeps ports 80 and 443."
