#!/bin/bash
set -euo pipefail
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q tar gzip xz bzip2 >/dev/null
else
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq tar gzip xz-utils bzip2 >/dev/null
fi
echo "TAR archives are ready in the file manager."
