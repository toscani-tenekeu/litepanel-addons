#!/bin/bash
set -uo pipefail
cd /
rm -rf /etc/litepanel/path /usr/local/lib/litepanel/bin /usr/local/lib/litepanel/account-path
rmdir /usr/local/lib/litepanel 2>/dev/null || true
