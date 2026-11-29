#!/bin/bash
set -uo pipefail
for jail in sshd litepanel; do
  if fail2ban-client status "$jail" >/dev/null 2>&1; then
    fail2ban-client status "$jail"
    echo
  fi
done
