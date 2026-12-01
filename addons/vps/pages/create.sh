#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="$LP_INPUT_NAME"
[[ "$name" =~ ^[a-z0-9][a-z0-9-]{0,19}$ ]] || { echo "Use lowercase letters, digits and - for the name." >&2; exit 1; }
case "$LP_INPUT_OS" in
  "Ubuntu 24.04") img=ubuntu/24.04/cloud ;; "Debian 12") img=debian/12/cloud ;; "AlmaLinux 9") img=almalinux/9/cloud ;;
  *) echo "Pick a system." >&2; exit 1 ;;
esac
ct=$(cname "$LP_USER" "$name")
# Limits first, before any create work: servers made or being made count.
count=$(( $(of_user "$LP_USER" | grep -c . || true) + $(ls "$WORK" 2>/dev/null | grep -c "^lp-$LP_USER-" || true) ))
pkg=$(num "${LP_LIMIT_VPS:-}" 0)   # the account's package; empty = unlimited
[ "$pkg" -gt 0 ] && [ "$count" -ge "$pkg" ] && { echo "Your package allows $pkg VPS. Delete one to create another." >&2; exit 1; }
max=$(num "${LP_SETTING_MAX_PER_ACCOUNT:-}" 2)
[ "$max" -gt 0 ] && [ "$count" -ge "$max" ] && { echo "Your account can have $max VPS." >&2; exit 1; }
if incus info "$ct" >/dev/null 2>&1 || [ -e "$WORK/$ct" ]; then echo "You already have a VPS named $name." >&2; exit 1; fi
port=$(next_port)
pass=$(genpass)
install -d -m 700 "$WORK"
pwf=$(mktemp "$WORK/.pw-XXXXXX"); printf '%s' "$pass" > "$pwf"
echo "Creating $ct" > "$WORK/$ct"
background "lp-vps-$ct" /bin/bash "$LP_ADDON_DIR/build.sh" "$LP_DATA_DIR" "$ct" "$img" \
  "$(num "${LP_SETTING_CPU:-}" 1)" "$(num "${LP_SETTING_MEMORY_MB:-}" 1024)" "$(num "${LP_SETTING_DISK_GB:-}" 10)" "$port" "$LP_USER" "$pwf"
echo "$name is being created ($LP_INPUT_OS). It takes a minute or two the first time."
echo "Connect with: ssh root@$(pubhost) -p $port"
echo "Root password: $pass   (shown only once)"
