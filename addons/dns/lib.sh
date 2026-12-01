# Shared by the DNS addon scripts.
set -euo pipefail

DBDIR=/var/lib/litepanel-dns
DB=$DBDIR/pdns.sqlite3

conf_dir() { if [ "$LP_FAMILY" = rhel ]; then echo /etc/pdns; else echo /etc/powerdns; fi; }
pdns_user() { if [ "$LP_FAMILY" = rhel ]; then echo pdns; else echo pdns; fi; }

# PowerDNS 4 reads record names relative to the zone ("@", "www");
# PowerDNS 5 wants full names ("example.com.", "www.example.com.").
# Read when needed: on a fresh server PowerDNS isn't installed yet when this file loads.
pdns_major() { pdnsutil --version 2>/dev/null | sed -n 's/^pdnsutil \([0-9]*\).*/\1/p' | head -1; }
rname() { # zone label
  local major; major=$(pdns_major)
  if [ "${major:-4}" -ge 5 ]; then
    if [ "$2" = "@" ]; then echo "$1."; else echo "$2.$1."; fi
  else
    echo "$2"
  fi
}

# pdnsutil runs as the pdns user so the database stays its own.
pu() { runuser -u "$(pdns_user)" -- pdnsutil --config-dir="$(conf_dir)" "$@"; }

ipv4() {
  if [ -n "${LP_SETTING_IPV4:-}" ]; then echo "$LP_SETTING_IPV4"; return; fi
  ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}'
}

ns1() {
  local n="${LP_SETTING_NS1:-}"
  [ -n "$n" ] || n=$(hostname -f 2>/dev/null || hostname)
  echo "${n%.}"
}

# A name server must be a full name (ns1.example.com) that resolves on the internet.
check_ns1() {
  case "$(ns1)" in
    *.*) ;;
    *) echo "Warning: the name server is \"$(ns1)\", which is not a full name. Set this server's hostname to a full name under Settings (for example server.example.com), or set \"Primary name server\" in this addon's settings; zones then use it." ;;
  esac
}

ttl() { case "${LP_SETTING_TTL:-}" in ''|*[!0-9]*) echo 3600 ;; *) echo "$LP_SETTING_TTL" ;; esac; }

valid_ip4() { [[ "$1" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; }

# Listen on this server's own addresses only, so a local resolver on 127.0.0.53 keeps working.
# The server's own IPv4 addresses, without virtual bridges (Docker, Incus, LXD,
# libvirt): those have their own DNS (dnsmasq) and PowerDNS can't bind there.
listen_addrs() {
  local ifc addr out=""
  while read -r _ ifc _ addr _; do
    case "$ifc" in docker*|br-*|veth*|virbr*|incusbr*|lxdbr*|cni*|flannel*|cali*) continue ;; esac
    [ -d "/sys/class/net/$ifc/bridge" ] && continue
    out="$out,${addr%/*}"
  done < <(ip -o -4 addr show scope global 2>/dev/null)
  out=${out#,}
  [ -n "$out" ] || out=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}')
  echo "$out"
}

write_conf() {
  local d; d=$(conf_dir)
  [ -f "$d/pdns.conf.orig" ] || cp "$d/pdns.conf" "$d/pdns.conf.orig" 2>/dev/null || true
  cat > "$d/pdns.conf" <<CONF
# Managed by litePanel (DNS addon). The original is pdns.conf.orig.
launch=gsqlite3
gsqlite3-database=$DB
local-address=$(listen_addrs)
local-port=53
default-ttl=$(ttl)
default-soa-content=$(ns1). hostmaster.@ 0 10800 3600 604800 3600
setuid=$(pdns_user)
setgid=$(pdns_user)
# New zones made with pdnsutil are seen at once (no 5-minute zone cache).
zone-cache-refresh-interval=0
CONF
  if [ -d "$d/pdns.d" ]; then
    for f in "$d"/pdns.d/*.conf; do if [ -e "$f" ]; then mv "$f" "$f.litepanel-off"; fi; done
  fi
}

zone_exists() { pu list-zone "$1" >/dev/null 2>&1; }

# Drops cached answers for a zone so changes show at once.
flush() { pdns_control purge "$1\$" >/dev/null 2>&1 || true; }

# A new zone: SOA and NS for the name servers, plus A (and AAAA) for @ and www.
make_zone() { # zone
  local z=$1 ip6="${LP_SETTING_IPV6:-}" ip4
  zone_exists "$z" && return 0
  ip4=$(ipv4)
  # A reseller's own name servers come with the domain.added event.
  local n1="${LP_EVENT_NS1:-}" n2="${LP_EVENT_NS2:-}"
  if [ -n "$n1" ]; then
    pu create-zone "$z" "${n1%.}" >/dev/null
    pu replace-rrset "$z" "$(rname "$z" @)" SOA "$(ttl)" "${n1%.}. hostmaster.$z. 0 10800 3600 604800 3600" >/dev/null 2>&1 || true
    [ -n "$n2" ] && pu add-record "$z" "$(rname "$z" @)" NS "$(ttl)" "${n2%.}." >/dev/null
  else
    pu create-zone "$z" "$(ns1)" >/dev/null
    [ -n "${LP_SETTING_NS2:-}" ] && pu add-record "$z" "$(rname "$z" @)" NS "$(ttl)" "${LP_SETTING_NS2%.}." >/dev/null
  fi
  if valid_ip4 "$ip4"; then
    pu add-record "$z" "$(rname "$z" @)" A "$(ttl)" "$ip4" >/dev/null
    pu add-record "$z" "$(rname "$z" www)" A "$(ttl)" "$ip4" >/dev/null
  fi
  if [ -n "$ip6" ]; then
    pu add-record "$z" "$(rname "$z" @)" AAAA "$(ttl)" "$ip6" >/dev/null
    pu add-record "$z" "$(rname "$z" www)" AAAA "$(ttl)" "$ip6" >/dev/null
  fi
  pu rectify-zone "$z" >/dev/null 2>&1 || true
  flush "$z"
  echo "Zone $z created."
  check_ns1
}

# The account's zones: its domains that have a zone on this server.
my_zones() { local d; for d in ${LP_DOMAINS:-}; do zone_exists "$d" && echo "$d"; done; return 0; }
