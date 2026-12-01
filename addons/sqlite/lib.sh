# Shared by the SQLite addon scripts.
set -euo pipefail
cd /
engine() { echo "SQLite $(sqlite3 --version 2>/dev/null | cut -d' ' -f1)"; }
as_user() { runuser -u "$LP_USER" -- "$@"; }
