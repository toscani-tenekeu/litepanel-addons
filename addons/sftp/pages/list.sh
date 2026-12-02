#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"
st=$(passwd -S "$u" 2>/dev/null | awk '{print $2}')
case "$st" in P|PS) pw="Set" ;; *) pw="Not set" ;; esac
[ "${LP_SETTING_PASSWORDS:-1}" = "1" ] || pw="Keys only"
keys=0; [ -f "/home/$u/.ssh/authorized_keys" ] && keys=$(grep -cE '^(ssh-|ecdsa-|sk-)' "/home/$u/.ssh/authorized_keys" || true)
host=$(hostname -f 2>/dev/null || hostname)
on=no; { [ "$pw" = Set ] || [ "${keys:-0}" -gt 0 ]; } && on=yes
printf '[{"id":"%s","user":"%s","host":"%s","port":"%s","password":"%s","keys":%s,"on":"%s","deletable":false}]\n' "$u" "$u" "$host" "$(ssh_port)" "$pw" "${keys:-0}" "$on"
