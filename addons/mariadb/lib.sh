# Shared by the MariaDB addon scripts.
set -euo pipefail

sql() { mariadb --protocol=socket -uroot -N -B -e "$1"; }

cnf_path() {
  if [ "$LP_FAMILY" = rhel ]; then echo /etc/my.cnf.d/litepanel.cnf; else echo /etc/mysql/mariadb.conf.d/99-litepanel.cnf; fi
}

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }

write_cnf() {
  cat > "$(cnf_path)" <<CNF
# Managed by litePanel (MariaDB addon).
[mysqld]
bind-address = 127.0.0.1
skip-name-resolve
performance_schema = OFF
innodb_buffer_pool_size = $(num "${LP_SETTING_BUFFER_POOL_MB:-}" 128)M
max_connections = $(num "${LP_SETTING_MAX_CONNECTIONS:-}" 100)
CNF
}

genpass() { head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-20; }

check_pass() { [[ "$1" =~ ^[A-Za-z0-9!#%+,.:=?@^_~-]{8,64}$ ]]; }

# Every database (and user) of an account starts with "<user>_".
own() { [[ "$1" =~ ^${LP_USER}_[a-z0-9_]{1,32}$ ]]; }

users_of() { sql "SELECT User FROM mysql.user WHERE User LIKE '$(printf '%s' "$1" | sed 's/_/\\_/g')\\_%' AND Host='localhost'"; }
dbs_of() { sql "SELECT SCHEMA_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME LIKE '$(printf '%s' "$1" | sed 's/_/\\_/g')\\_%'"; }
