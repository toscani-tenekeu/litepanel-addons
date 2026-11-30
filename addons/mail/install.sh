#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then
  rpm -q epel-release >/dev/null 2>&1 || dnf install -y -q epel-release
  # EPEL's OpenDKIM needs libmemcached from CRB (CodeReady Builder).
  dnf install -y -q dnf-plugins-core >/dev/null
  dnf config-manager --set-enabled crb 2>/dev/null || dnf config-manager --set-enabled powertools 2>/dev/null || true
  dnf install -y -q postfix dovecot opendkim opendkim-tools openssl
else
  apt-get update -qq
  echo "postfix postfix/main_mailer_type select No configuration" | debconf-set-selections
  apt-get install -y -qq postfix dovecot-imapd dovecot-pop3d dovecot-lmtpd opendkim opendkim-tools openssl >/dev/null
fi
if ! dovecot_ok; then
  echo "This server has Dovecot $(dovecot --version | cut -d' ' -f1). The mail addon supports Dovecot 2.3 for now (not 2.4, used by Debian 13)." >&2
  exit 1
fi
# Postfix may have no main.cf after "No configuration".
[ -f /etc/postfix/main.cf ] || cp /usr/share/postfix/main.cf.debian /etc/postfix/main.cf 2>/dev/null || touch /etc/postfix/main.cf
bash "$LP_ADDON_DIR/configure.sh"
