# Sourced after $SITEINI/$d changed ($old holds the previous content): redraw the map and the
# site (nginx's upload limit follows post_max_size), or put the old settings back.
undo() {
  if [ -n "$old" ]; then printf '%s\n' "$old" > "$SITEINI/$d"; chmod 600 "$SITEINI/$d"; else rm -f -- "${SITEINI:?}/$d"; fi
  write_ini_map; nginx_render "$d" >/dev/null 2>&1 || true
}
write_ini_map
if ! nginx_render "$d" 2>/tmp/lp-php-err.$$; then
  undo; echo "The change was undone because nginx refused it: $(tail -1 /tmp/lp-php-err.$$)" >&2; rm -f /tmp/lp-php-err.$$; exit 1
fi
rm -f /tmp/lp-php-err.$$
if [ -s "$SITEINI/$d" ]; then echo "PHP settings of $d: $(tr '\n' ' ' < "$SITEINI/$d")"; else echo "$d uses the server's PHP settings."; fi
