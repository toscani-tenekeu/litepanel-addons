#!/bin/bash
set -euo pipefail
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q epel-release >/dev/null 2>&1 || true; dnf install -y -q 7zip >/dev/null 2>/dev/null || dnf install -y -q p7zip p7zip-plugins >/dev/null
else
  apt-get update -qq >/dev/null 2>&1 || true; DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq 7zip >/dev/null 2>/dev/null || DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq p7zip-full >/dev/null
fi
# 7-Zip calls itself 7z (p7zip) or 7zz (7-zip.org); litePanel looks for both.
command -v 7z >/dev/null || command -v 7zz >/dev/null || { echo "7-Zip could not be installed." >&2; exit 1; }
echo "7-Zip and RAR archives are ready in the file manager."
