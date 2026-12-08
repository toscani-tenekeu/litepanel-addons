#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"
host=$(hostname -f 2>/dev/null || hostname); port=$(ssh_port)
if is_member "$u"; then
  access="On"
  cmd="ssh $u@$host"; [ "$port" = 22 ] || cmd="$cmd -p $port"
else
  access="Off"; cmd="-"
fi
st=$(passwd -S "$u" 2>/dev/null | awk '{print $2}')
case "$st" in P|PS) pw="Set" ;; *) pw="Not set" ;; esac
if ! allow_pw; then pw="Not allowed (keys only)"; fi
keys=0
if runuser -u "$u" -- test -f "/home/$u/.ssh/authorized_keys"; then keys=$(runuser -u "$u" -- grep -cE '^(ssh-|ecdsa-|sk-)' "/home/$u/.ssh/authorized_keys" 2>/dev/null || true); fi
printf '[{"id":"%s","server":"%s","port":"%s","user":"%s","command":"%s","access":"%s","password":"%s","keys":%s,"deletable":false}]\n' "$u" "$host" "$port" "$u" "$cmd" "$access" "$pw" "${keys:-0}"
