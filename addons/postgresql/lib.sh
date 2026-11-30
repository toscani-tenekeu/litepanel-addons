# Shared by the PostgreSQL addon scripts.
set -euo pipefail
cd /

psql_() { runuser -u postgres -- psql -X -q -t -A -v ON_ERROR_STOP=1 -d postgres "$@"; }
sql() { psql_ -c "$1"; }

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
genpass() { head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-20; }
check_pass() { [[ "$1" =~ ^[A-Za-z0-9!#%+,.:=?@^_~-]{8,64}$ ]]; }

# Every database (and role) of an account starts with "<user>_".
own() { [[ "$1" =~ ^${LP_USER}_[a-z0-9_]{1,32}$ ]]; }
dbs_of() { sql "SELECT datname FROM pg_database WHERE datname LIKE '$(printf '%s' "$1" | sed 's/_/\\_/g')\\_%' ORDER BY 1"; }
roles_of() { sql "SELECT rolname FROM pg_roles WHERE rolname LIKE '$(printf '%s' "$1" | sed 's/_/\\_/g')\\_%'"; }

engine() { echo "PostgreSQL $(sql 'SHOW server_version' | cut -d' ' -f1)"; }

hba_file() { sql 'SHOW hba_file'; }
