# Shared by the MongoDB addon scripts.
set -euo pipefail
cd /
ADMINPASS="$LP_DATA_DIR/admin.pass"   # the panel's own MongoDB admin (root only)
REGD="$LP_DATA_DIR/dbs"               # dbs/<user>: one database name per line (empty ones don't show in MongoDB)
num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
genpass() { head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-24; }
own() { [[ "$1" =~ ^${LP_USER}_[a-z0-9_]{1,32}$ ]]; }

# Runs JavaScript as the admin. The password is read from its file inside mongosh, never on a command line.
mjs() {
  mongosh --quiet --nodb --eval "const pw = require('fs').readFileSync('$ADMINPASS', 'utf8').trim();
    const db0 = connect('mongodb://lpadmin:' + encodeURIComponent(pw) + '@127.0.0.1:27017/admin?authSource=admin');
    $1"
}
engine() { echo "MongoDB $(mongod --version 2>/dev/null | sed -n 's/^db version v\([0-9.]*\).*/\1/p' | head -1)"; }
dbs_of() { [ -f "$REGD/$1" ] && cat "$REGD/$1" || true; }
