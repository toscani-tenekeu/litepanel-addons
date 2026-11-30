# Shared by the apps addon scripts.
set -euo pipefail
# Steps run as the account's user must not start in the root-only addon folder.
cd /
REG="$LP_DATA_DIR/installs"   # installs/<user>__<domain> holds key=value lines
genpass() { head -c 96 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-${1:-20}; }
reg_file() { echo "$REG/${1}__${2}"; }
get() { sed -n "s/^$2=//p" "$1" | head -1; }
