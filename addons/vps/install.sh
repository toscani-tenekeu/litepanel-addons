#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then
  . /etc/os-release
  if [ "${VERSION_ID%%.*}" -ge 10 ]; then
    echo "Incus is not packaged for $PRETTY_NAME yet (the neil/incus COPR and EPEL have no build for EL 10). Use AlmaLinux, Rocky or CentOS Stream 9, Ubuntu or Debian for VPS." >&2; exit 1
  fi
  rpm -q epel-release >/dev/null 2>&1 || dnf install -y -q epel-release
  # Incus for AlmaLinux and Rocky comes from its COPR repository, as Incus's documentation says.
  dnf install -y -q dnf-plugins-core >/dev/null
  dnf config-manager --set-enabled crb 2>/dev/null || true
  dnf -y -q copr enable neil/incus >/dev/null
  dnf install -y -q incus incus-tools jq
else
  . /etc/os-release
  if [ "$ID" = debian ] && [ "${VERSION_ID%%.*}" = 12 ]; then
    echo "deb http://deb.debian.org/debian bookworm-backports main" > /etc/apt/sources.list.d/backports.list
    apt-get update -qq; apt-get install -y -qq -t bookworm-backports incus >/dev/null
  else
    apt-get update -qq; apt-get install -y -qq incus >/dev/null
  fi
  apt-get install -y -qq jq >/dev/null
fi
# Inside a container (nested), the default ID range can be larger than the
# range this container has; shrink it to fit, or nothing can start.
if systemd-detect-virt -cq 2>/dev/null; then
  range=$(awk 'NR==1 {print $3}' /proc/self/uid_map)
  want=$(( range - 1000000 ))
  if [ "$want" -ge 65536 ] && [ "$range" -lt 4294967295 ]; then
    for f in /etc/subuid /etc/subgid; do
      if grep -q '^root:' "$f"; then sed -i "s/^root:.*/root:1000000:$want/" "$f"; else echo "root:1000000:$want" >> "$f"; fi
    done
  fi
fi
systemctl enable --now incus >/dev/null 2>&1 || true
systemctl restart incus 2>/dev/null || true
if ! incus storage show default >/dev/null 2>&1; then incus admin init --minimal; fi
install -d -m 700 "$WORK"
incus version
incus_docker_forward
echo "Incus is ready. Accounts can create containers on their VPS page."
