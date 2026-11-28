#!/usr/bin/env bash
# Helper for the local security lab.
# Usage: ./scripts/lab.sh {up|down|reset|status|logs [svc]|baseline <target>|fullscan <target>}
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || cp .env.example .env
set -a; . ./.env; set +a

NET="security-lab_lab-internal"
ZAP_IMG="ghcr.io/zaproxy/zaproxy:${ZAP_TAG:-stable}"
REPORTS="$(pwd)/zap/reports"

target_url() {
  case "${1:-}" in
    juice|juice-shop) echo "http://juice-shop:3000" ;;
    dvwa)             echo "http://dvwa" ;;
    http://*|https://*) echo "$1" ;;
    *) echo "Target harus: juice | dvwa | http://<host-internal>" >&2; exit 1 ;;
  esac
}

zap_scan() {
  local script="$1" url; url="$(target_url "$2")"
  local name; name="$(echo "$2" | tr -c 'a-zA-Z0-9' '_')-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$REPORTS"; chmod 777 "$REPORTS"
  echo "[*] $script -> $url (laporan: zap/reports/$name.html)"
  docker run --rm --network "$NET" -v "$REPORTS:/zap/wrk:rw" "$ZAP_IMG" \
    "$script" -t "$url" -r "$name.html" -J "$name.json" -I \
    -z "-config start.checkForUpdates=false" || true
}

case "${1:-}" in
  up)
    mkdir -p "$REPORTS"; chmod 777 "$REPORTS"
    docker compose up -d
    cat <<MSG

Lab berjalan (hanya di 127.0.0.1):
  DVWA        http://127.0.0.1:${DVWA_PORT:-8081}   (admin / password)
  Juice Shop  http://127.0.0.1:${JUICESHOP_PORT:-3000}
  ZAP UI      http://127.0.0.1:${ZAP_WEBSWING_PORT:-8080}/zap/
  ZAP proxy   127.0.0.1:${ZAP_PROXY_PORT:-8090}
MSG
    ;;
  down)    docker compose down ;;
  reset)   docker compose down -v && "$0" up ;;
  status)  docker compose ps ;;
  logs)    shift; docker compose logs -f "$@" ;;
  baseline) zap_scan zap-baseline.py "${2:-}" ;;
  fullscan) zap_scan zap-full-scan.py "${2:-}" ;;
  *) sed -n '2,3p' "$0"; exit 1 ;;
esac
