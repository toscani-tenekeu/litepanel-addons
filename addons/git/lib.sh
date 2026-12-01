# Shared by the Git deploy addon scripts.
set -euo pipefail
cd /
REG="$LP_DATA_DIR/repos"   # repos/<user>__<domain>: key=value lines
get() { sed -n "s/^$2=//p" "$1" | head -1; }
reg_file() { echo "$REG/${1}__${2}"; }
key_of() { echo "/home/$1/.ssh/litepanel_deploy"; }
# git as the account, with its deploy key; a new host's key is accepted the first time.
git_as() { # user dir args...
  local u=$1 d=$2; shift 2
  runuser -u "$u" -- env HOME="/home/$u" GIT_TERMINAL_PROMPT=0 \
    GIT_SSH_COMMAND="ssh -i $(key_of "$u") -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o BatchMode=yes" \
    git -C "$d" "$@"
}
ensure_key() { # user
  local u=$1 k; k=$(key_of "$u")
  [ -f "$k" ] && return 0
  runuser -u "$u" -- sh -c 'mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"' 
  runuser -u "$u" -- env HOME="/home/$u" ssh-keygen -q -t ed25519 -N '' -C "litepanel-deploy-$u@$(hostname -f 2>/dev/null || hostname)" -f "$k"
}
valid_url() { [[ "$1" =~ ^(https://[A-Za-z0-9.-]+(:[0-9]+)?/[A-Za-z0-9._~/-]+|[A-Za-z0-9._-]+@[A-Za-z0-9.-]+:[A-Za-z0-9._~/-]+)$ ]]; }
valid_branch() { [[ "$1" =~ ^[A-Za-z0-9._/-]{1,100}$ ]] && [[ "$1" != *..* ]] && [[ "$1" != -* ]]; }
pull() { # user domain -> prints the result
  local u=$1 d=$2 f dir b
  f=$(reg_file "$u" "$d"); dir="/home/$u/sites/$d/public"; b=$(get "$f" branch)
  git_as "$u" "$dir" fetch --quiet origin "$b" 2>&1 | tail -3
  git_as "$u" "$dir" reset --quiet --hard "origin/$b" 2>&1 | tail -3
  git_as "$u" "$dir" log -1 --format='%h %s' 2>/dev/null
}
