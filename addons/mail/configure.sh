#!/bin/bash
# Writes the Postfix, Dovecot and OpenDKIM settings. Safe to run again.
. "$LP_ADDON_DIR/lib.sh"
ensure_files
host=$(mailhost)

# TLS: the SSL addon's certificate for the mail name when there is one, else the panel's
# own Let's Encrypt certificate when it covers that name, else a self-signed one.
cert="$LP_DATA_DIR/tls/cert.pem"; key="$LP_DATA_DIR/tls/key.pem"
ssl="/var/lib/litepanel-addons/data/ssl/certs/$host"
panel=/var/lib/litepanel/tls
if [ -s "$ssl/fullchain.pem" ]; then
  cert="$ssl/fullchain.pem"; key="$ssl/privkey.pem"
elif [ -s "$panel/cert.pem" ] && [ -s "$panel/key.pem" ] && openssl x509 -in "$panel/cert.pem" -noout -checkhost "$host" 2>/dev/null | grep -q 'does match'; then
  cert="$panel/cert.pem"; key="$panel/key.pem"
elif [ ! -s "$cert" ] || ! openssl x509 -in "$cert" -noout -subject 2>/dev/null | grep -q "CN *= *$host"; then
  install -d -m 700 "$LP_DATA_DIR/tls"
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$host" -keyout "$key" -out "$cert" >/dev/null 2>&1
  chmod 600 "$key"
fi

# Spam filter (Rspamd): checks incoming mail; mail it marks goes to the Junk folder.
spam_milter=""
if [ "${LP_SETTING_SPAM_FILTER:-0}" = "1" ]; then
  if ! command -v rspamd >/dev/null 2>&1; then
    if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q rspamd; else apt-get install -y -qq rspamd >/dev/null; fi
  fi
  install -d -m 755 /etc/rspamd/local.d
  cat > /etc/rspamd/local.d/worker-proxy.inc <<CONF
# Managed by litePanel (mail addon).
milter = yes;
bind_socket = "127.0.0.1:11332";
timeout = 120s;
upstream "local" { default = yes; self_scan = yes; }
CONF
  cat > /etc/rspamd/local.d/actions.conf <<CONF
# Managed by litePanel (mail addon): mark at 6, refuse at 15.
add_header = 6;
reject = 15;
greylist = null;
CONF
  echo 'enabled = false; # Managed by litePanel: OpenDKIM signs.' > /etc/rspamd/local.d/dkim_signing.conf
  echo 'enabled = false; # Managed by litePanel: no Redis needed.' > /etc/rspamd/local.d/greylist.conf
  systemctl enable rspamd >/dev/null 2>&1; systemctl restart rspamd
  spam_milter=", inet:127.0.0.1:11332"
  sieve_before=1
else
  sieve_before=0
  if systemctl is-active -q rspamd 2>/dev/null; then systemctl disable --now rspamd >/dev/null 2>&1 || true; fi
fi
install -d -m 755 /etc/dovecot/litepanel-sieve
cat > /etc/dovecot/litepanel-sieve/spam.sieve <<'SIEVE'
# Managed by litePanel (mail addon): mail marked as spam goes to Junk.
require ["fileinto"];
if anyof (header :contains "X-Spam" "Yes", header :contains "X-Spam-Status" "Yes") { fileinto "Junk"; stop; }
SIEVE
sievec /etc/dovecot/litepanel-sieve/spam.sieve 2>/dev/null || true

# Postfix.
mb=$(( $(num "${LP_SETTING_MAX_MESSAGE_MB:-}" 50) * 1024 * 1024 ))
rbl=""
[ "${LP_SETTING_BLOCKLIST:-1}" = "1" ] && rbl=", reject_rbl_client zen.spamhaus.org"
postconf -e \
  "myhostname = $host" \
  "mydestination = localhost" \
  "inet_interfaces = all" \
  "smtpd_banner = \$myhostname ESMTP" \
  "biff = no" \
  "append_dot_mydomain = no" \
  "virtual_mailbox_domains = texthash:$PF/domains" \
  "virtual_mailbox_maps = texthash:$PF/mailboxes" \
  "virtual_alias_maps = texthash:$PF/aliases" \
  "virtual_transport = lmtp:unix:private/dovecot-lmtp" \
  "smtpd_sender_login_maps = texthash:$PF/senders" \
  "smtpd_tls_cert_file = $cert" \
  "smtpd_tls_key_file = $key" \
  "smtpd_tls_security_level = may" \
  "smtp_tls_security_level = may" \
  "smtpd_tls_auth_only = yes" \
  "smtpd_sasl_type = dovecot" \
  "smtpd_sasl_path = private/auth" \
  "smtpd_sasl_auth_enable = no" \
  "smtpd_helo_required = yes" \
  "disable_vrfy_command = yes" \
  "smtpd_helo_restrictions = permit_mynetworks, reject_invalid_helo_hostname, reject_non_fqdn_helo_hostname" \
  "smtpd_recipient_restrictions = permit_sasl_authenticated, permit_mynetworks, reject_unauth_destination, reject_non_fqdn_recipient, reject_unknown_recipient_domain$rbl" \
  "message_size_limit = $mb" \
  "mailbox_size_limit = 0" \
  "milter_default_action = accept" \
  "smtpd_milters = inet:127.0.0.1:8891$spam_milter" \
  "non_smtpd_milters = inet:127.0.0.1:8891"
# Submission (587, STARTTLS) and SMTPS (465): signed-in senders only, and only as themselves.
for svc in submission/inet smtps/inet; do
  postconf -M "$svc=${svc%%/*} inet n - n - - smtpd"
  postconf -P "$svc/syslog_name=postfix/${svc%%/*}" \
    "$svc/smtpd_sasl_auth_enable=yes" \
    "$svc/smtpd_client_restrictions=permit_sasl_authenticated,reject" \
    "$svc/smtpd_sender_restrictions=reject_sender_login_mismatch" \
    "$svc/smtpd_recipient_restrictions=permit_sasl_authenticated,reject"
done
postconf -P "submission/inet/smtpd_tls_security_level=encrypt" "smtps/inet/smtpd_tls_wrappermode=yes"

# Dovecot: only the mailboxes from litePanel, not system accounts.
for f in /etc/dovecot/conf.d/10-auth.conf; do
  if [ -f "$f" ]; then sed -i 's/^\(!include auth-system.conf.ext\)/#\1  # off: litePanel mailboxes only/' "$f"; fi
done
if dovecot24; then
cat > /etc/dovecot/conf.d/99-litepanel.conf <<CONF
# Managed by litePanel (mail addon). Dovecot 2.4 syntax.
protocols = imap pop3 lmtp
mail_driver = maildir
mail_path = ~/Maildir
mail_inbox_path =
first_valid_uid = 1000
auth_mechanisms = plain login
auth_allow_cleartext = no
ssl = required
ssl_server_cert_file = $cert
ssl_server_key_file = $key
mail_plugins {
  quota = yes
}
protocol imap {
  mail_plugins {
    imap_quota = yes
  }
}
# Debian's default strips the domain for LMTP (system users); mailboxes here are full addresses.
protocol lmtp {
  auth_username_format = %{user | lower}
  mail_plugins {
    sieve = yes
  }
}
# Each mailbox's own Sieve script (autoresponder), and the spam rule before it.
sieve_script personal {
  type = personal
  driver = file
  path = ~/sieve
  active_path = ~/.dovecot.sieve
}
$( [ "$sieve_before" = 1 ] && printf 'sieve_script spam {\n  type = before\n  driver = file\n  path = /etc/dovecot/litepanel-sieve/spam.sieve\n}\n' )
# One quota root; each mailbox's limit comes from the user list (grace: 10 MB by default).
quota "Mailbox" {
}
passdb litepanel {
  driver = passwd-file
  passwd_file_path = $DV/users
}
# One-click webmail sign-in from the panel: short-lived extra passwords (mailboxes-login.sh).
passdb litepanel-sso {
  driver = passwd-file
  passwd_file_path = $DV/sso
}
userdb litepanel {
  driver = passwd-file
  passwd_file_path = $DV/users
}
# Every mailbox gets the usual folders, created and subscribed, so webmail and mail apps
# find Sent, Drafts, Junk, Trash and Archive without asking.
namespace inbox {
  inbox = yes
  mailbox Drafts {
    special_use = \\Drafts
    auto = subscribe
  }
  mailbox Sent {
    special_use = \\Sent
    auto = subscribe
  }
  mailbox Junk {
    special_use = \\Junk
    auto = subscribe
  }
  mailbox Trash {
    special_use = \\Trash
    auto = subscribe
  }
  mailbox Archive {
    special_use = \\Archive
    auto = subscribe
  }
}
service lmtp {
  unix_listener /var/spool/postfix/private/dovecot-lmtp {
    mode = 0600
    user = postfix
    group = postfix
  }
}
service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}
CONF
else
cat > /etc/dovecot/conf.d/99-litepanel.conf <<CONF
# Managed by litePanel (mail addon).
protocols = imap pop3 lmtp
mail_location = maildir:~/Maildir
first_valid_uid = 1000
auth_mechanisms = plain login
disable_plaintext_auth = yes
ssl = required
ssl_cert = <$cert
ssl_key = <$key
mail_plugins = \$mail_plugins quota
passdb {
  driver = passwd-file
  args = scheme=SHA512-CRYPT username_format=%Lu $DV/users
}
passdb {
  driver = passwd-file
  args = username_format=%Lu $DV/sso
}
userdb {
  driver = passwd-file
  args = username_format=%Lu $DV/users
}
protocol imap {
  mail_plugins = \$mail_plugins imap_quota
}
protocol lmtp {
  mail_plugins = \$mail_plugins sieve
}
plugin {
  quota = maildir:Mailbox
  quota_grace = 5%%
  # Each mailbox's own Sieve script (autoresponder), and the spam rule before it.
  sieve = file:~/sieve;active=~/.dovecot.sieve
$( [ "$sieve_before" = 1 ] && echo '  sieve_before = /etc/dovecot/litepanel-sieve/spam.sieve' )
}
# Every mailbox gets the usual folders, created and subscribed, so webmail and mail apps
# find Sent, Drafts, Junk, Trash and Archive without asking.
namespace inbox {
  inbox = yes
  mailbox Drafts {
    special_use = \\Drafts
    auto = subscribe
  }
  mailbox Sent {
    special_use = \\Sent
    auto = subscribe
  }
  mailbox Junk {
    special_use = \\Junk
    auto = subscribe
  }
  mailbox Trash {
    special_use = \\Trash
    auto = subscribe
  }
  mailbox Archive {
    special_use = \\Archive
    auto = subscribe
  }
}
service lmtp {
  unix_listener /var/spool/postfix/private/dovecot-lmtp {
    mode = 0600
    user = postfix
    group = postfix
  }
}
service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}
CONF
fi

# OpenDKIM on 127.0.0.1:8891.
install -d -m 750 -o opendkim -g opendkim "$DKIM" "$DKIM/keys"
[ -f "$DKIM/KeyTable" ] || install -m 640 -o opendkim -g opendkim /dev/null "$DKIM/KeyTable"
[ -f "$DKIM/SigningTable" ] || install -m 640 -o opendkim -g opendkim /dev/null "$DKIM/SigningTable"
printf '127.0.0.1\n::1\nlocalhost\n' > "$DKIM/TrustedHosts"
cat > /etc/opendkim.conf <<CONF
# Managed by litePanel (mail addon).
Syslog yes
UMask 007
Mode sv
Socket inet:8891@127.0.0.1
KeyTable refile:$DKIM/KeyTable
SigningTable refile:$DKIM/SigningTable
InternalHosts refile:$DKIM/TrustedHosts
ExternalIgnoreList refile:$DKIM/TrustedHosts
OversignHeaders From
UserID opendkim
CONF
# Debian and Ubuntu pass the socket from /etc/default/opendkim; point it at the same place.
if [ -f /etc/default/opendkim ]; then
  sed -i 's|^SOCKET=.*|SOCKET=inet:8891@127.0.0.1|' /etc/default/opendkim
  grep -q '^SOCKET=' /etc/default/opendkim || echo 'SOCKET=inet:8891@127.0.0.1' >> /etc/default/opendkim
  if [ -x /lib/opendkim/opendkim.service.generate ]; then /lib/opendkim/opendkim.service.generate; systemctl daemon-reload; fi
fi

doveconf -n >/dev/null
postfix check
systemctl enable postfix dovecot opendkim >/dev/null 2>&1
systemctl restart opendkim dovecot postfix
regen
echo "Mail is ready on $host (SMTP 25, 465, 587; IMAP 993; POP3 995)."
case "$host" in
  *.*) ;;
  *) echo "Warning: the mail server name \"$host\" is not a full name, so other mail servers will refuse its mail. Set this server's hostname to a full name under Settings (for example mail.example.com), or set \"Mail server name\" in this addon's settings." ;;
esac
