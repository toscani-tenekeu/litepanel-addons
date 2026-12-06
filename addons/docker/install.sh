#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
. /etc/os-release
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q dnf-plugins-core >/dev/null
  dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo >/dev/null
  dnf install -y -q docker-ce docker-ce-cli containerd.io docker-compose-plugin
else
  apt-get update -qq
  apt-get install -y -qq ca-certificates curl gnupg >/dev/null
  install -d -m 755 /etc/apt/keyrings
  curl -fsSL "https://download.docker.com/linux/$ID/gpg" | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" > /etc/apt/sources.list.d/docker.list
  apt-get update -qq
  apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-compose-plugin >/dev/null
fi
install -d -m 700 "$STACKS"
systemctl enable --now docker >/dev/null 2>&1
incus_docker_forward
docker version --format 'Docker {{.Server.Version}}'
docker compose version
