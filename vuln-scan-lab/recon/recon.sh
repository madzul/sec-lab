#!/usr/bin/env bash
# Staged recon against a lab target (run inside the recon container).
# Usage: recon <target-ip|cidr> [stage]
#   stage: all (default) | discovery | ports | services | web | smb | misc | summary
# Only for targets inside this lab. Refuses anything outside LAB_SUBNET.
set -uo pipefail

TARGET="${1:-}"; STAGE="${2:-all}"
SUBNET="${LAB_SUBNET:-172.30.10.0/24}"
[ -n "$TARGET" ] || { sed -n '2,5p' "$0"; exit 1; }
case "$STAGE" in all|discovery|ports|services|web|smb|misc|summary) ;;
  *) echo "Stage tidak dikenal: $STAGE" >&2; exit 1 ;; esac

in_lab() {
  python3 - "$1" "$SUBNET" <<'PY'
import ipaddress, sys
t, s = sys.argv[1], ipaddress.ip_network(sys.argv[2])
try:
    n = ipaddress.ip_network(t, strict=False)
except ValueError:
    sys.exit(1)
sys.exit(0 if n.subnet_of(s) else 1)
PY
}
in_lab "$TARGET" || { echo "[!] $TARGET di luar $SUBNET. Recon hanya untuk target lab." >&2; exit 1; }

OUT="/recon/output/$(echo "$TARGET" | tr '/' '_')"
mkdir -p "$OUT"
log() { echo; echo "==== [$(date +%H:%M:%S)] $* ===="; }

open_ports() {  # comma list of open TCP ports from the full scan
  [ -f "$OUT/02-ports-tcp.gnmap" ] || return 0
  grep -oE '[0-9]+/open/tcp' "$OUT/02-ports-tcp.gnmap" | cut -d/ -f1 | sort -un | paste -sd, -
}
has_port() { [[ ",$(open_ports)," == *",$1,"* ]]; }

hosts() { echo "${TARGET%%/*}"; }

stage_discovery() {
  log "1. Host discovery ($TARGET)"
  arp-scan --localnet --interface eth0 2>/dev/null | tee "$OUT/01-arp-scan.txt" || true
  nmap -sn -PE -PS21,22,80,445 -PA80 "$TARGET" -oA "$OUT/01-discovery"
}

stage_ports() {
  for h in $(hosts); do
    log "2. Port scan TCP penuh ($h)"
    nmap -Pn -p- --min-rate 2000 -T4 "$h" -oA "$OUT/02-ports-tcp"
    log "2b. Port scan UDP top 50 ($h)"
    nmap -Pn -sU --top-ports 50 -T4 "$h" -oA "$OUT/02-ports-udp"
  done
}

stage_services() {
  local p; p="$(open_ports)"; [ -n "$p" ] || { echo "[!] Jalankan stage 'ports' dulu"; return; }
  for h in $(hosts); do
    log "3. Service/version + OS + default scripts ($h, port $p)"
    nmap -Pn -sV -sC -O --version-intensity 7 -p "$p" "$h" -oA "$OUT/03-services"
    xsltproc "$OUT/03-services.xml" -o "$OUT/03-services.html" 2>/dev/null || true
  done
}

stage_web() {
  for h in $(hosts); do
    for port in 80 8080 8180; do
      has_port "$port" || continue
      local url="http://$h:$port"
      log "4. Web enum $url"
      whatweb -a 3 "$url" | tee "$OUT/04-whatweb-$port.txt"
      gobuster dir -q -u "$url" -w /usr/share/dirb/wordlists/common.txt -t 30 \
        -o "$OUT/04-gobuster-$port.txt" || true
      nikto -h "$url" -maxtime 10m -output "$OUT/04-nikto-$port.txt" || true
    done
  done
}

stage_smb() {
  for h in $(hosts); do
    has_port 445 || has_port 139 || continue
    log "5. SMB/NetBIOS enum ($h)"
    nbtscan "$h" | tee "$OUT/05-nbtscan.txt"
    smbclient -N -L "//$h" 2>&1 | tee "$OUT/05-smb-shares.txt"
    smbmap -H "$h" 2>&1 | tee "$OUT/05-smbmap.txt"
    enum4linux -a "$h" > "$OUT/05-enum4linux.txt" 2>&1 || true
    nmap -Pn -p 139,445 --script 'smb-os-discovery,smb-enum-shares,smb-enum-users,smb-protocols' \
      "$h" -oN "$OUT/05-smb-nse.txt"
  done
}

stage_misc() {
  for h in $(hosts); do
    log "6. Banner grabbing & servis lain ($h)"
    : > "$OUT/06-banners.txt"
    for port in $(open_ports | tr ',' ' '); do
      printf '\n--- %s:%s ---\n' "$h" "$port" >> "$OUT/06-banners.txt"
      timeout 4 nc -nv -w 3 "$h" "$port" </dev/null >> "$OUT/06-banners.txt" 2>&1 || true
    done
    has_port 21 && nmap -Pn -p21 --script 'ftp-anon,ftp-syst' "$h" -oN "$OUT/06-ftp.txt"
    has_port 25 && nmap -Pn -p25 --script 'smtp-commands,smtp-enum-users' "$h" -oN "$OUT/06-smtp.txt"
    has_port 3306 && nmap -Pn -p3306 --script 'mysql-info,mysql-empty-password' "$h" -oN "$OUT/06-mysql.txt"
    has_port 5900 && nmap -Pn -p5900 --script 'vnc-info' "$h" -oN "$OUT/06-vnc.txt"
    onesixtyone "$h" public private community 2>/dev/null | tee "$OUT/06-snmp.txt" || true
  done
}

stage_summary() {
  log "7. Ringkasan"
  {
    echo "# Ringkasan recon: $TARGET"
    echo "Tanggal: $(date -Iseconds)"
    echo
    echo "## Port TCP terbuka"
    echo "$(open_ports)"
    echo
    echo "## Servis & versi"
    [ -f "$OUT/03-services.nmap" ] && grep -E '^[0-9]+/(tcp|udp)' "$OUT/03-services.nmap"
    echo
    echo "## OS"
    [ -f "$OUT/03-services.nmap" ] && grep -E '^(OS details|Running|Service Info)' "$OUT/03-services.nmap"
    echo
    echo "## UDP terbuka"
    [ -f "$OUT/02-ports-udp.nmap" ] && grep -E '^[0-9]+/udp +open ' "$OUT/02-ports-udp.nmap"
    echo
    echo "## Catatan analis"
    echo "- Kandidat vuln (cocokkan versi dengan searchsploit/CVE, lalu verifikasi di Greenbone/Nessus):"
    echo "- Kredensial/informasi yang bocor:"
    echo "- Prioritas tahap berikutnya:"
  } | tee "$OUT/00-SUMMARY.md"
  echo; echo "[+] Semua hasil: recon/output/$(basename "$OUT")/"
}

# A CIDR target: discover live hosts, then run the full recon per host.
if [[ "$TARGET" == */* ]]; then
  stage_discovery
  for h in $(grep 'Status: Up' "$OUT/01-discovery.gnmap" | awk '{print $2}'); do
    case " $(hostname -I) ${NESSUS_IP:-} ${OPENVAS_IP:-} " in *" $h "*) continue ;; esac  # skip self + scanners
    "$0" "$h" "$STAGE"
  done
  exit 0
fi

case "$STAGE" in
  all) stage_discovery; stage_ports; stage_services; stage_web; stage_smb; stage_misc; stage_summary ;;
  discovery|ports|services|web|smb|misc|summary) "stage_$STAGE" ;;
  *) echo "Stage tidak dikenal: $STAGE" >&2; exit 1 ;;
esac
