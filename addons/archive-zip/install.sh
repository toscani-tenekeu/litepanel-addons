#!/bin/bash
set -euo pipefail
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q zip unzip >/dev/null
else
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq zip unzip >/dev/null
fi
command -v zip >/dev/null && command -v unzip >/dev/null
echo "ZIP archives are ready in the file manager."
