# Shared by the Fail2ban addon scripts. Settings arrive as LP_SETTING_* variables.
set -euo pipefail

JAIL=/etc/fail2ban/jail.d/litepanel.local
FILTER=/etc/fail2ban/filter.d/litepanel.conf

num() { # value, default
  case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac
}

write_config() {
  local maxretry findtime bantime ignoreip panel
  maxretry=$(num "${LP_SETTING_MAXRETRY:-}" 5)
  findtime=$(num "${LP_SETTING_FINDTIME:-}" 10)
  bantime=$(num "${LP_SETTING_BANTIME:-}" 60)
  ignoreip="${LP_SETTING_IGNOREIP:-127.0.0.1/8 ::1}"
  if ! [[ "$ignoreip" =~ ^[0-9A-Fa-f.:/\ ,]*$ ]]; then
    echo "Never ban: use IP addresses or ranges separated by spaces." >&2
    exit 1
  fi
  panel=false
  [ "${LP_SETTING_PROTECT_PANEL:-1}" = "1" ] && panel=true

  install -d /etc/fail2ban/jail.d /etc/fail2ban/filter.d
  cp "$LP_ADDON_DIR/files/litepanel-filter.conf" "$FILTER"
  cat > "$JAIL" <<CONF
# Managed by the litePanel Fail2ban addon. Change these values in the panel.
[DEFAULT]
maxretry = $maxretry
findtime = ${findtime}m
bantime  = ${bantime}m
ignoreip = 127.0.0.1/8 ::1 $ignoreip
banaction = nftables-multiport
banaction_allports = nftables-allports
backend = systemd

[sshd]
enabled = true

[litepanel]
enabled = $panel
filter = litepanel
journalmatch = _SYSTEMD_UNIT=litepanel.service
action = %(banaction_allports)s
CONF
}
