#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
echo "Service: $(systemctl is-active postgresql || true)"
engine
echo "Databases: $(sql "SELECT count(*) FROM pg_database WHERE NOT datistemplate AND datname <> 'postgres'")"
