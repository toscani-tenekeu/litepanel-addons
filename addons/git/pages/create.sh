#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$LP_INPUT_DOMAIN"; url="${LP_INPUT_URL:-}"; b="${LP_INPUT_BRANCH:-main}"; auto=0
case "${LP_INPUT_AUTO:-}" in 1|true) auto=1 ;; esac
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your domains." >&2; exit 1 ;; esac
valid_url "$url" || { echo "Use an https:// address or an SSH address like git@github.com:you/site.git." >&2; exit 1; }
valid_branch "$b" || { echo "Invalid branch name." >&2; exit 1; }
[ ! -f "$(reg_file "$u" "$d")" ] || { echo "$d already deploys a repository." >&2; exit 1; }
folder=$(clean_folder "${LP_INPUT_FOLDER:-}"); [ -n "$folder" ] || folder="sites/$d/public"
valid_folder "$folder" || { echo "Use a folder inside your home, like apps/myapp." >&2; exit 1; }
for f in "$REG/${u}__"*; do
  [ -f "$f" ] || continue
  [ "$(get "$f" folder)" = "$folder" ] && { echo "Another repository already uses the folder $folder." >&2; exit 1; }
done
dir="/home/$u/$folder"
if [ "$folder" = "sites/$d/public" ]; then
  as_user "$u" test -d "$dir" || { echo "$d has no website folder." >&2; exit 1; }
else
  as_user "$u" mkdir -p "$dir" || { echo "Could not create the folder $folder." >&2; exit 1; }
fi
ensure_key "$u"
if as_user "$u" test -d "$dir/.git"; then
  # Already a clone (made by hand, or kept from before): use it as it is.
  have=$(git_as "$u" "$dir" remote get-url origin 2>/dev/null || true)
  [ "$have" = "$url" ] || { echo "The folder $folder is already a clone of another repository ($have)." >&2; exit 1; }
else
  others=$(as_user "$u" find "$dir" -mindepth 1 -maxdepth 1 ! -name index.html | head -1)
  if [ -n "$others" ] || { as_user "$u" test -f "$dir/index.html" && ! as_user "$u" grep -q 'is ready' "$dir/index.html"; }; then
    echo "The folder $folder isn't empty. Move or delete its files first." >&2; exit 1
  fi
  as_user "$u" rm -f -- "$dir/index.html"
  # A shallow clone, or a full one from servers that can't do shallow (plain HTTP hosting).
  if ! out=$(git_as "$u" "$dir" clone --quiet --branch "$b" --depth 50 -- "$url" . 2>&1) &&
     ! { [[ "$out" == *shallow* ]] && as_user "$u" find "$dir" -mindepth 1 -delete 2>/dev/null && out=$(git_as "$u" "$dir" clone --quiet --branch "$b" -- "$url" . 2>&1); }; then
    echo "Could not clone: $(printf '%s' "$out" | tail -2)" >&2
    case "$url" in *@*:*) echo "For a private repository, add this deploy key to it first: $(as_user "$u" cat "$(key_of "$u").pub")" >&2 ;; esac
    as_user "$u" find "$dir" -mindepth 1 -delete 2>/dev/null || true
    exit 1
  fi
fi
install -d -m 700 "$REG"
printf 'domain=%s\nurl=%s\nbranch=%s\nauto=%s\nfolder=%s\n' "$d" "$url" "$b" "$auto" "$folder" > "$(reg_file "$u" "$d")"
ensure_hook "$(reg_file "$u" "$d")"
# Empty: the steps are guessed from the repository's files; "-": none.
steps="${LP_INPUT_DEPLOY:-}"
[ -n "$steps" ] || steps=$(detect_deploy "$u" "$dir")
set_deploy "$u" "$d" "$steps"
echo "$url ($b) is in $folder for $d."
echo "Last commit: $(git_as "$u" "$dir" log -1 --format='%h %s')"
if [ -s "$DEPLOY/${u}__$d" ]; then
  echo "After each pull:"
  cat "$DEPLOY/${u}__$d"
  # The first run of the steps (they can take minutes: they run in the background).
  start_deploy "$u" "$d"
  deploy_word "$u" "$d" "$(wait_deploy "$u" "$d" 80)"
fi
