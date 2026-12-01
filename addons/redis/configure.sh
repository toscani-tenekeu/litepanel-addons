#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_conf
rc CONFIG SET maxmemory "$(num "${LP_SETTING_MAX_MEMORY_MB:-}" 256)mb" >/dev/null
echo "Redis uses up to $(num "${LP_SETTING_MAX_MEMORY_MB:-}" 256) MB."
