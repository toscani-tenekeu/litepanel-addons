#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 700 "$STORE"
[ -f "$LP_DATA_DIR/id_ed25519" ] || ssh-keygen -q -t ed25519 -N '' -C "litepanel-backup@$(hostname)" -f "$LP_DATA_DIR/id_ed25519"
cat > /etc/systemd/system/litepanel-backup.service <<UNIT
[Unit]
Description=litePanel backups

[Service]
Type=oneshot
Nice=10
IOSchedulingClass=idle
ExecStart=/bin/bash $LP_ADDON_DIR/run.sh --all
UNIT
bash "$LP_ADDON_DIR/configure.sh"
