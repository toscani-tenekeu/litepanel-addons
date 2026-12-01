# Shared by the Redis addon scripts.
set -euo pipefail
cd /
ADMINPASS="$LP_DATA_DIR/admin.pass"   # the panel's own Redis user (root only)
ACL=/etc/redis/litepanel-users.acl

conf_main() { if [ -f /etc/redis/redis.conf ]; then echo /etc/redis/redis.conf; else echo /etc/redis.conf; fi; }
svc() { if [ "$LP_FAMILY" = rhel ]; then echo redis; else echo redis-server; fi; }
redis_user() { if [ "$LP_FAMILY" = rhel ]; then echo redis; else echo redis; fi; }
num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
genpass() { head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-24; }
check_pass() { [[ "$1" =~ ^[A-Za-z0-9!#%+,.:=?@^_~-]{8,64}$ ]]; }

# redis-cli as the panel's admin user (password from a root-only file, never on the command line).
rc() { REDISCLI_AUTH="$(cat "$ADMINPASS")" redis-cli --no-auth-warning --user lpadmin "$@"; }

user_of() { echo "$1"; }   # the Redis user of an account has the account's name
exists_user() { rc ACL GETUSER "$1" 2>/dev/null | grep -q .; }
engine() { echo "Redis $(redis-server --version | sed -n 's/.*v=\([0-9.]*\).*/\1/p')"; }

# Writes the include with our settings; the distribution's redis.conf stays as it was.
write_conf() {
  local mm; mm=$(num "${LP_SETTING_MAX_MEMORY_MB:-}" 256)
  cat > /etc/redis/litepanel.conf <<CONF
# Managed by litePanel (Redis addon).
bind 127.0.0.1 -::1
protected-mode yes
port 6379
aclfile $ACL
maxmemory ${mm}mb
maxmemory-policy allkeys-lru
CONF
  local main; main=$(conf_main)
  grep -q '^include /etc/redis/litepanel.conf' "$main" || printf '\n# litePanel\ninclude /etc/redis/litepanel.conf\n' >> "$main"
}
