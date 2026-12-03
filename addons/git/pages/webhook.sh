#!/bin/bash
# Shows the address and secret to paste into GitHub, GitLab or Gitea. "regenerate" makes new ones first.
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
[ "${LP_ACTION:-}" != "webhook-new" ] || sed -i '/^token=/d;/^secret=/d' "$f"
ensure_hook "$f"
b=$(get "$f" branch)
[ "${LP_ACTION:-}" != "webhook-new" ] || echo "New webhook address and secret. The old ones no longer work."
echo "Push to $b deploys $LP_ROW_ID."
echo
echo "URL: ${LP_PANEL_URL:-https://your-panel}/hook/git/$(get "$f" token)"
echo "Secret: $(get "$f" secret)"
echo
echo "GitHub: Settings, Webhooks, Add webhook. Content type application/json, event: just the push event."
echo "GitLab: Settings, Webhooks. Secret token, trigger: push events."
echo "Gitea: Settings, Webhooks, Add webhook, Gitea. Content type application/json, trigger: push events."
case "${LP_PANEL_URL:-}" in https://*) ;; *) echo; echo "This panel has no HTTPS: GitHub and GitLab will refuse to call it. Turn on HTTPS in the panel settings first." ;; esac
