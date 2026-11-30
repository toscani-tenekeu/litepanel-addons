#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
echo "Add this line to ~/.ssh/authorized_keys of the remote user:"
echo
cat "$LP_DATA_DIR/id_ed25519.pub"
