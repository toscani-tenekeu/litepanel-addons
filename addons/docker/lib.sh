# Shared by the Docker addon scripts.
set -euo pipefail
cd /
STACKS=/opt/litepanel-stacks
valid_stack() { [[ "$1" =~ ^[a-z0-9][a-z0-9_-]{0,39}$ ]] && [ -f "$STACKS/$1/compose.yaml" ]; }
dc() { local n=$1; shift; docker compose -p "lp-$n" --project-directory "$STACKS/$n" -f "$STACKS/$n/compose.yaml" "$@"; }
background() {
  local unit=$1; shift
  if systemctl is-active --quiet "$unit"; then echo "Already running."; return 0; fi
  systemd-run --quiet --unit="$unit" --collect "$@"
}

# Docker sets the FORWARD policy to DROP, which cuts Incus containers (incusbr0) off the network.
# A small unit, run each time Docker starts, lets the bridge through Docker's DOCKER-USER chain.
# The Docker and VPS addons both install it; it does nothing unless both are there.
incus_docker_forward() {
  cat > /usr/local/sbin/litepanel-incus-docker <<'SH'
#!/bin/sh
# Managed by litePanel: let Incus containers through Docker's firewall.
ip link show incusbr0 >/dev/null 2>&1 || exit 0
for t in iptables ip6tables; do
  command -v $t >/dev/null 2>&1 || continue
  $t -nL DOCKER-USER >/dev/null 2>&1 || continue
  $t -C DOCKER-USER -i incusbr0 -j ACCEPT 2>/dev/null || $t -I DOCKER-USER -i incusbr0 -j ACCEPT
  $t -C DOCKER-USER -o incusbr0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT 2>/dev/null \
    || $t -I DOCKER-USER -o incusbr0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
done
exit 0
SH
  chmod 755 /usr/local/sbin/litepanel-incus-docker
  cat > /etc/systemd/system/litepanel-incus-docker.service <<'UNIT'
[Unit]
Description=litePanel: let Incus containers through Docker's firewall
After=docker.service incus.service
PartOf=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/litepanel-incus-docker

[Install]
WantedBy=multi-user.target docker.service
UNIT
  systemctl daemon-reload
  systemctl enable litepanel-incus-docker >/dev/null 2>&1 || true
  systemctl restart litepanel-incus-docker 2>/dev/null || /usr/local/sbin/litepanel-incus-docker
}
