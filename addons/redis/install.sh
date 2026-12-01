#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q redis; else apt-get update -qq; apt-get install -y -qq redis-server >/dev/null; fi
install -d -m 750 -o "$(redis_user)" -g "$(redis_user)" /etc/redis 2>/dev/null || true
if [ ! -s "$ADMINPASS" ]; then genpass > "$ADMINPASS"; chmod 600 "$ADMINPASS"; fi
# The panel's admin user, and the default (no-password) user turned off.
if [ ! -s "$ACL" ]; then
  { echo "user default off"; echo "user lpadmin on #$(printf '%s' "$(cat "$ADMINPASS")" | sha256sum | cut -d' ' -f1) ~* &* +@all"; } > "$ACL"
fi
chown "$(redis_user):$(redis_user)" "$ACL"; chmod 640 "$ACL"
write_conf
systemctl enable "$(svc)" >/dev/null 2>&1
systemctl restart "$(svc)"
for _ in $(seq 1 20); do rc PING >/dev/null 2>&1 && break; sleep 0.5; done
rc PING >/dev/null
engine
