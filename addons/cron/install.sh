#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q cronie; else apt-get update -qq; apt-get install -y -qq cron >/dev/null; fi
systemctl enable --now "$(cron_svc)" >/dev/null 2>&1
install_env
# Existing jobs get the account's PATH too (refreshed on every update).
for u in $(getent group litepanel-users | cut -d: -f4 | tr ',' ' '); do
  cur=$(crontab -u "$u" -l 2>/dev/null) || continue
  [ -n "$cur" ] || continue
  printf '%s\n' "$cur" | with_env "$u" | crontab -u "$u" -
done
echo "Cron is running ($(cron_svc))."
