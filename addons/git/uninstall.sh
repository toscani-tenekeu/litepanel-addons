#!/bin/bash
systemctl disable --now litepanel-git-pull.timer >/dev/null 2>&1 || true
rm -f /etc/systemd/system/litepanel-git-pull.service /etc/systemd/system/litepanel-git-pull.timer
rm -rf /var/lib/litepanel-git
systemctl daemon-reload
echo "Repositories are no longer updated; their files stay in place."
