#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; f="/home/$u/.ssh/authorized_keys"
rows=()
if runuser -u "$u" -- test -f "$f"; then
  while IFS= read -r line; do
    [[ "$line" =~ ^(ssh-|ecdsa-|sk-) ]] || continue
    id=$(printf '%s' "$line" | sha1sum | cut -c1-12)
    tmp=$(mktemp); printf '%s\n' "$line" > "$tmp"
    info=$(ssh-keygen -l -f "$tmp" 2>/dev/null || true); rm -f "${tmp:?}"
    fp=$(echo "$info" | awk '{print $2}'); type=$(echo "$info" | awk '{gsub(/[()]/,"",$NF); print $NF}')
    comment=$(echo "$line" | awk '{print $3}' | tr -d '"\\')
    rows+=("{\"id\":\"$id\",\"type\":\"$type\",\"fingerprint\":\"$fp\",\"comment\":\"$comment\"}")
  done < <(runuser -u "$u" -- cat "$f" 2>/dev/null || true)
fi
(IFS=,; echo "[${rows[*]:-}]")
