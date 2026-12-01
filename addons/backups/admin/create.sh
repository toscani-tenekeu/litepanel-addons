#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
what="${LP_INPUT_WHAT:-Whole panel}"
case "$what" in
  "Whole panel")
    background lp-backup-panel "$LP_ADDON_DIR/make.sh" panel
    echo "Backing up the whole panel (settings, addons and every account) in the background." ;;
  "One account")
    u="${LP_INPUT_ACCOUNT:-}"
    valid_user "$u" && litepanel backup export-account "$u" >/dev/null 2>&1 || { echo "No account named $u." >&2; exit 1; }
    background "lp-backup-$u" "$LP_ADDON_DIR/make.sh" account "$u" "$(available)"
    echo "Backing up $u in the background (a reseller with all its accounts)." ;;
  "Import from a URL")
    url="${LP_INPUT_URL:-}"
    [[ "$url" =~ ^https://[A-Za-z0-9.-]+(:[0-9]+)?/[^[:space:]]*$ ]] || { echo "Give an https:// link to a litePanel backup." >&2; exit 1; }
    install -d -m 700 "$STORE/_import"
    out="$STORE/_import/import-$(date +%Y%m%d-%H%M%S).tar.gz"
    curl -fsSL --proto =https --max-time 3600 -o "$out.part" "$url" || { rm -f "$out.part"; echo "The download failed." >&2; exit 1; }
    tar -tzf "$out.part" manifest.json >/dev/null 2>&1 || tar -tzf "$out.part" meta.txt >/dev/null 2>&1 || { rm -f "$out.part"; echo "This is not a litePanel backup." >&2; exit 1; }
    mv "$out.part" "$out"; chmod 600 "$out"
    echo "Imported. Restore it from the list." ;;
  *) echo "Pick what to back up." >&2; exit 1 ;;
esac
