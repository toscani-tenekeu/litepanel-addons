# Shared by the visitor statistics scripts.
set -euo pipefail
cd /
LOGS=/var/log/nginx/litepanel
SITES_REG=/var/lib/litepanel-addons/data/nginx/sites
CACHE="$LP_DATA_DIR/cache"
