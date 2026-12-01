#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
systemd-run --quiet --unit=lp-backup-all --collect --property=Nice=10 --property=IOSchedulingClass=idle \
  --setenv=LP_ADDON_DIR="$LP_ADDON_DIR" --setenv=LP_DATA_DIR="$LP_DATA_DIR" /bin/bash "$LP_ADDON_DIR/schedule.sh" --now
task_of lp-backup-all
echo "Backing up every account whose schedule is due, in the background."
