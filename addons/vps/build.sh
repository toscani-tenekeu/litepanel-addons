#!/bin/bash
# build.sh <data dir> <container> <image> <cpu> <memory MB> <disk GB> <port> <owner> <password file>
set -uo pipefail
cd /
data=$1; ct=$2; img=$3; cpu=$4; mem=$5; disk=$6; port=$7; owner=$8; pwf=$9
pass=$(cat "$pwf"); rm -f -- "$pwf"
log="$data/creating/$ct"
userdata=$(cat <<YAML
#cloud-config
ssh_pwauth: true
disable_root: false
chpasswd:
  expire: false
  users:
    - {name: root, password: "$pass", type: text}
write_files:
  - path: /etc/ssh/sshd_config.d/00-litepanel.conf
    content: |
      PermitRootLogin yes
      PasswordAuthentication yes
packages: [openssh-server]
runcmd:
  - [sh, -c, "systemctl enable --now ssh 2>/dev/null || systemctl enable --now sshd"]
YAML
)
{
  echo "Creating $ct from $img..."
  incus --quiet launch "images:$img" "$ct" \
    -c limits.cpu="$cpu" -c limits.memory="${mem}MiB" -c security.privileged=false \
    -c user.litepanel.owner="$owner" -c user.litepanel.sshport="$port" -c user.litepanel.image="$img" \
    -c cloud-init.user-data="$userdata" -d root,size="${disk}GiB" 2>&1 \
  && incus config device add "$ct" ssh proxy listen="tcp:0.0.0.0:$port" connect="tcp:127.0.0.1:22" >/dev/null \
  && echo "done"
} > "$log.out" 2>&1
if grep -q '^done$' "$log.out"; then
  rm -f -- "$log" "$log.out"
else
  # Keep one readable line for the page.
  echo "ERROR: $(tr -d '\r' < "$log.out" | grep -v '^Creating' | grep -v '^\s*$' | tail -1 | tr -cd '[:print:]' | cut -c1-200)" >> "$log"
  rm -f -- "$log.out"
fi
