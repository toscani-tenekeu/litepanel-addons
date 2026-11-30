#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n=$(incus list --format csv -c n 2>/dev/null | grep -c '^lp-' || true)
if [ "${n:-0}" -gt 0 ]; then echo "There are still $n account containers. Delete them first (or delete the accounts)." >&2; exit 1; fi
systemctl disable --now incus incus.socket 2>/dev/null || true
echo "Incus stopped. Remove the incus package to delete it completely."
