#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
mariadb --version
echo "Service: $(systemctl is-active mariadb)"
echo "Databases: $(sql "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME NOT IN ('mysql','information_schema','performance_schema','sys')")"
echo "Memory: $(ps -o rss= -C mariadbd 2>/dev/null | awk '{s+=$1} END {printf "%d MB", s/1024}')"
