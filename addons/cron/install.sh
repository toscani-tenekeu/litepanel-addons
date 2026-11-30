#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q cronie; else apt-get update -qq; apt-get install -y -qq cron >/dev/null; fi
systemctl enable --now "$(cron_svc)" >/dev/null 2>&1
echo "Cron is running ($(cron_svc))."
