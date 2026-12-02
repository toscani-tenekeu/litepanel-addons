#!/bin/bash
# Settings for a mail app, one row per mailbox and protocol.
. "$LP_ADDON_DIR/lib.sh"
ensure_files
host=$(mailhost); rows=()
while IFS='|' read -r addr user quota hash susp; do
  [ "$user" = "$LP_USER" ] || continue
  for p in "Incoming (IMAP)|993|SSL/TLS" "Incoming (POP3)|995|SSL/TLS" "Outgoing (SMTP)|587|STARTTLS" "Outgoing (SMTP)|465|SSL/TLS"; do
    IFS='|' read -r proto port sec <<< "$p"
    rows+=("{\"id\":\"$addr:$port\",\"address\":\"$addr\",\"protocol\":\"$proto\",\"server\":\"$host\",\"port\":\"$port\",\"security\":\"$sec\",\"username\":\"$addr\"}")
  done
done < "$MB"
(IFS=,; echo "[${rows[*]}]")
