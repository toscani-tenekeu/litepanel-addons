#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
# Site files in /home stay; only the web server and its config go.
rm -rf /etc/nginx/litepanel /etc/nginx/conf.d/litepanel.conf
systemctl disable --now nginx 2>/dev/null || true
if [ "$LP_FAMILY" = rhel ]; then dnf remove -y -q nginx || true; else apt-get purge -y -qq nginx nginx-common >/dev/null || true; fi
echo "nginx removed. Website files in /home/<user>/sites were kept."
