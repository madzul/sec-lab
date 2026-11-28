#!/usr/bin/env bash
# Helper for the vulnerability scanning lab.
# Usage: ./scripts/lab.sh {up [target|recon|greenbone|nessus|all]|recon [ip|cidr] [stage]|shell|down|reset|status|logs [svc]|gb-password|targets}
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || cp .env.example .env
set -a; . ./.env; set +a

ALL_PROFILES=(--profile recon --profile greenbone --profile nessus)

profiles_for() {
  case "${1:-target}" in
    target|"") echo "" ;;
    recon)     echo "--profile recon" ;;
    greenbone) echo "--profile greenbone" ;;
    nessus)    echo "--profile nessus" ;;
    all)       echo "--profile all" ;;
    *) echo "Pilihan: target | recon | greenbone | nessus | all" >&2; exit 1 ;;
  esac
}

check_nessus() {
  if [ -z "${NESSUS_ACTIVATION_CODE:-}" ] || [ -z "${NESSUS_PASSWORD:-}" ]; then
    echo "[!] Isi NESSUS_ACTIVATION_CODE dan NESSUS_PASSWORD di .env dulu." >&2
    echo "    Kode Nessus Essentials gratis: https://www.tenable.com/products/nessus/nessus-essentials" >&2
    exit 1
  fi
}

case "${1:-}" in
  up)
    what="${2:-target}"
    case "$what" in nessus|all) check_nessus ;; esac
    # shellcheck disable=SC2046
    docker compose $(profiles_for "$what") up -d
    echo
    echo "Lab berjalan (UI hanya di 127.0.0.1):"
    echo "  Metasploitable2  ${MSF2_IP:-172.30.10.10}  (hanya di network internal lab-targets)"
    case "$what" in recon|all)
      echo "  Recon box        ./scripts/lab.sh recon   (atau ./scripts/lab.sh shell)" ;;
    esac
    case "$what" in greenbone|all)
      echo "  Greenbone (GSA)  http://127.0.0.1:${GSA_PORT:-9392}  (admin / admin, ganti: ./scripts/lab.sh gb-password)"
      echo "                   Sinkronisasi feed pertama bisa 30+ menit." ;;
    esac
    case "$what" in nessus|all)
      echo "  Nessus           https://127.0.0.1:${NESSUS_PORT:-8834}  (${NESSUS_USERNAME:-admin} / password di .env)"
      echo "                   Download plugin pertama bisa 15-60 menit." ;;
    esac
    ;;
  recon)
    tgt="${2:-${MSF2_IP:-172.30.10.10}}"; stage="${3:-all}"
    mkdir -p recon/output
    docker compose --profile recon up -d --build recon
    docker compose --profile recon exec recon recon "$tgt" "$stage"
    ;;
  shell)
    docker compose --profile recon up -d --build recon
    docker compose --profile recon exec recon bash
    ;;
  down)    docker compose "${ALL_PROFILES[@]}" down ;;
  reset)   docker compose "${ALL_PROFILES[@]}" down -v ;;
  status)  docker compose "${ALL_PROFILES[@]}" ps ;;
  logs)    shift; docker compose "${ALL_PROFILES[@]}" logs -f "$@" ;;
  gb-password)
    pw="${GSA_ADMIN_PASSWORD:-}"
    [ -n "$pw" ] || { read -rsp "Password baru admin Greenbone: " pw; echo; }
    docker compose "${ALL_PROFILES[@]}" exec -u gvmd gvmd gvmd --user=admin --new-password="$pw"
    echo "[+] Password admin Greenbone diganti."
    ;;
  targets)
    echo "Target scan (dari Greenbone/Nessus):"
    echo "  Metasploitable2  ${MSF2_IP:-172.30.10.10}"
    echo "  Subnet lab       ${LAB_SUBNET:-172.30.10.0/24}  (recon box: ${RECON_IP:-172.30.10.40})"
    ;;
  *) sed -n '2,3p' "$0"; exit 1 ;;
esac
