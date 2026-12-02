#!/bin/bash
# Installs a certificate the account pasted: checks it, its key and the domain before touching anything.
. "$LP_ADDON_DIR/lib.sh"
d="${LP_INPUT_DOMAIN:-}"
own_site "$d" || exit 1
tmp=$(mktemp -d); trap 'rm -rf "${tmp:?}"' EXIT
umask 077
printf '%s\n' "${LP_INPUT_CERT:-}" > "$tmp/cert.pem"
printf '%s\n' "${LP_INPUT_CHAIN:-}" > "$tmp/chain.pem"
printf '%s\n' "${LP_INPUT_KEY:-}" > "$tmp/key.pem"
openssl x509 -in "$tmp/cert.pem" -noout 2>/dev/null </dev/null || { echo "The certificate is not valid. Paste it with its -----BEGIN CERTIFICATE----- line." >&2; exit 1; }
if [ -n "$(tr -d '[:space:]' < "$tmp/chain.pem")" ]; then
  openssl x509 -in "$tmp/chain.pem" -noout 2>/dev/null </dev/null || { echo "The chain is not valid. Paste the intermediate certificates, each with its -----BEGIN CERTIFICATE----- line." >&2; exit 1; }
else : > "$tmp/chain.pem"; fi
openssl pkey -in "$tmp/key.pem" -noout -passin pass: 2>/dev/null </dev/null || { echo "The private key is not valid, or it is protected by a password. Paste an unencrypted key." >&2; exit 1; }
a=$(openssl x509 -in "$tmp/cert.pem" -noout -pubkey 2>/dev/null | openssl sha256)
b=$(openssl pkey -in "$tmp/key.pem" -pubout -passin pass: 2>/dev/null | openssl sha256)
[ "$a" = "$b" ] || { echo "The private key does not match the certificate." >&2; exit 1; }
openssl x509 -in "$tmp/cert.pem" -noout -checkhost "$d" 2>/dev/null | grep -q 'does match' || { echo "This certificate does not cover $d." >&2; exit 1; }
openssl x509 -in "$tmp/cert.pem" -noout -checkend 0 >/dev/null || { echo "This certificate has expired." >&2; exit 1; }
out="$CERTS/$d"
install -d -m 700 "$out"
cat "$tmp/cert.pem" "$tmp/chain.pem" > "$out/fullchain.pem"
install -m 600 "$tmp/key.pem" "$out/privkey.pem"
# No "names" file: the renewal job only looks after certificates it issued itself.
rm -f "$out/names" "$out/issued_at" "$out/staging"; : > "$out/custom"
rm -f "$NOAUTO/$d"
write_snippet "$d"; reload_nginx
echo "Your certificate is installed for $d. It does not renew by itself: upload a new one before it expires."
