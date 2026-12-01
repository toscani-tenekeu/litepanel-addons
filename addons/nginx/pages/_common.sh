# Shared by the redirect, protected-folder and error-page pages.
. "$LP_ADDON_DIR/lib.sh"
extras_init
# Applies a change to one site; if nginx refuses it, the list is put back as it was.
commit() { # file backup domain
  write_extra "$3"
  if ! apply 2>/tmp/lp-nginx-err.$$; then
    cp -f "$2" "$1"; write_extra "$3"; apply >/dev/null 2>&1 || true
    echo "nginx refused this: $(tail -2 /tmp/lp-nginx-err.$$)" >&2; rm -f /tmp/lp-nginx-err.$$; rm -f "$2"; exit 1
  fi
  rm -f "$2" /tmp/lp-nginx-err.$$
}
rows_of() { # file -> lines of this account
  awk -F'|' -v u="$LP_USER" '$2 == u' "$1"
}
del_row() { # file id
  grep -q "^$2|$LP_USER|" "$1" || { echo "Not found." >&2; exit 1; }
  local d; d=$(awk -F'|' -v i="$2" '$1 == i {print $3}' "$1")
  cp -f "$1" "$1.bak"
  awk -F'|' -v i="$2" '$1 != i' "$1" > "$1.new" && mv -f "$1.new" "$1"; chmod 600 "$1"
  commit "$1" "$1.bak" "$d"
}
