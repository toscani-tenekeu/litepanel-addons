# Shared by this backup part's hooks. LP_EVENT_USERNAME is the account,
# LP_EVENT_DIR the backup's folder, LP_EVENT_PARTS the parts asked for and
# LP_EVENT_SELECT (restore only) one item to put back instead of everything.
set -euo pipefail
cd /
u="${LP_EVENT_USERNAME:-}"
dir="${LP_EVENT_DIR:-}"
[[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] || { echo "Invalid account" >&2; exit 1; }
[[ "$dir" == /var/backups/litepanel/* || "$dir" == /var/lib/litepanel-addons/* || "$dir" == /tmp/* ]] && [ -d "$dir" ] || { echo "Invalid backup folder" >&2; exit 1; }
wanted() { case " ${LP_EVENT_PARTS//,/ } " in *" $1 "*|*" all "*) return 0 ;; *) return 1 ;; esac; }
sel="${LP_EVENT_SELECT:-}"
