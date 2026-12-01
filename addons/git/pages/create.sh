#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$LP_INPUT_DOMAIN"; url="${LP_INPUT_URL:-}"; b="${LP_INPUT_BRANCH:-main}"; auto=0
case "${LP_INPUT_AUTO:-}" in 1|true) auto=1 ;; esac
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your domains." >&2; exit 1 ;; esac
valid_url "$url" || { echo "Use an https:// address or an SSH address like git@github.com:you/site.git." >&2; exit 1; }
valid_branch "$b" || { echo "Invalid branch name." >&2; exit 1; }
dir="/home/$u/sites/$d/public"
[ -d "$dir" ] || { echo "$d has no website folder." >&2; exit 1; }
[ ! -f "$(reg_file "$u" "$d")" ] || { echo "$d already deploys a repository." >&2; exit 1; }
others=$(find "$dir" -mindepth 1 -maxdepth 1 ! -name index.html | head -1)
if [ -n "$others" ] || { [ -f "$dir/index.html" ] && ! grep -q 'is ready' "$dir/index.html"; }; then
  echo "The folder sites/$d/public isn't empty. Move or delete its files first." >&2; exit 1
fi
ensure_key "$u"
[ -f "$dir/index.html" ] && runuser -u "$u" -- rm -f -- "$dir/index.html"
if ! out=$(git_as "$u" "$dir" clone --quiet --branch "$b" --depth 50 -- "$url" . 2>&1); then
  echo "Could not clone: $(printf '%s' "$out" | tail -2)" >&2
  case "$url" in *@*:*) echo "For a private repository, add this deploy key to it first: $(cat "$(key_of "$u").pub")" >&2 ;; esac
  runuser -u "$u" -- find "$dir" -mindepth 1 -delete 2>/dev/null || true
  exit 1
fi
install -d -m 700 "$REG"
printf 'domain=%s\nurl=%s\nbranch=%s\nauto=%s\n' "$d" "$url" "$b" "$auto" > "$(reg_file "$u" "$d")"
echo "$url ($b) is on $d."
echo "Last commit: $(git_as "$u" "$dir" log -1 --format='%h %s')"
