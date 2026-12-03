# Managed by litePanel (Cron jobs addon). bash reads this file (BASH_ENV) before each cron job of a
# hosting account. The crontab's PATH line holds the account's PATH (written from
# /etc/litepanel/path/<user> by the cron addon, which the account itself can't read); this puts the
# account's own command folder first again, so "php" is its websites' version even after a change.
_lp_b="/usr/local/lib/litepanel/bin/$(/usr/bin/id -un)"
if [ -d "$_lp_b" ]; then
  case ":$PATH:" in *":$_lp_b:"*) ;; *) PATH="$_lp_b:$PATH"; export PATH ;; esac
fi
unset _lp_b
