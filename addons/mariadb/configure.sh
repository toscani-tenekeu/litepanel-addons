#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_cnf
systemctl restart mariadb
echo "Saved. MariaDB restarted."
