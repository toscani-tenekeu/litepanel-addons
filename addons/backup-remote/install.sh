#!/bin/bash
set -euo pipefail
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q epel-release >/dev/null 2>&1 || true; dnf install -y -q rclone openssh-clients >/dev/null
else
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq rclone openssh-client >/dev/null
fi
bash "$LP_ADDON_DIR/configure.sh"
echo "Every new backup is also copied to the remote storage once it is set."
