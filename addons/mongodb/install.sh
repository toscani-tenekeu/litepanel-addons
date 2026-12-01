#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
. /etc/os-release
key=/usr/share/keyrings/mongodb-server-8.0.gpg
if [ "$LP_FAMILY" = rhel ]; then
  cat > /etc/yum.repos.d/mongodb-org-8.0.repo <<REPO
[mongodb-org-8.0]
name=MongoDB 8.0
baseurl=https://repo.mongodb.org/yum/redhat/${VERSION_ID%%.*}/mongodb-org/8.0/x86_64/
gpgcheck=1
enabled=1
gpgkey=https://pgp.mongodb.com/server-8.0.asc
REPO
  dnf install -y -q mongodb-org
else
  case "$ID:$VERSION_CODENAME" in
    ubuntu:noble|ubuntu:jammy) line="https://repo.mongodb.org/apt/ubuntu $VERSION_CODENAME/mongodb-org/8.0 multiverse" ;;
    debian:bookworm) line="https://repo.mongodb.org/apt/debian bookworm/mongodb-org/8.0 main" ;;
    *) echo "MongoDB 8.0 is not published for $PRETTY_NAME yet." >&2; exit 1 ;;
  esac
  command -v gpg >/dev/null || apt-get install -y -qq gnupg >/dev/null
  curl -fsSL --proto =https https://pgp.mongodb.com/server-8.0.asc | gpg --dearmor --yes -o "$key"
  echo "deb [ arch=amd64 signed-by=$key ] $line" > /etc/apt/sources.list.d/mongodb-org-8.0.list
  apt-get update -qq
  apt-get install -y -qq mongodb-org >/dev/null
fi
install -d -m 700 "$REGD"
[ -f /etc/mongod.conf.orig ] || cp /etc/mongod.conf /etc/mongod.conf.orig
dbpath=/var/lib/mongodb; [ "$LP_FAMILY" = rhel ] && dbpath=/var/lib/mongo
cat > /etc/mongod.conf <<CONF
# Managed by litePanel (MongoDB addon). The original is mongod.conf.orig.
storage:
  dbPath: $dbpath
systemLog:
  destination: file
  logAppend: true
  path: /var/log/mongodb/mongod.log
net:
  port: 27017
  bindIp: 127.0.0.1
processManagement:
  timeZoneInfo: /usr/share/zoneinfo
security:
  authorization: enabled
CONF
systemctl enable mongod >/dev/null 2>&1
systemctl restart mongod
for _ in $(seq 1 60); do mongosh --quiet --nodb --eval "try { connect('mongodb://127.0.0.1:27017/admin').runCommand({ping:1}); print('up') } catch (e) {}" 2>/dev/null | grep -q up && break; sleep 1; done
# The first user may be created over localhost while there are none (MongoDB's localhost exception).
if [ ! -s "$ADMINPASS" ]; then
  genpass > "$ADMINPASS"; chmod 600 "$ADMINPASS"
  mongosh --quiet --nodb --eval "const pw = require('fs').readFileSync('$ADMINPASS', 'utf8').trim();
    connect('mongodb://127.0.0.1:27017/admin').createUser({ user: 'lpadmin', pwd: pw, roles: ['root'] })" >/dev/null
fi
mjs "print(db0.runCommand({ ping: 1 }).ok)" | grep -q 1
engine
