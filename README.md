# sec-lab: Lab KS-304 Penetration Testing & Vulnerability Assessment

Lab latihan berbasis Docker untuk mata kuliah KS-304 (MTI, Pascasarjana UNLA). Satu lingkungan, tiga tahap yang mengikuti alur perkuliahan: **recon → vulnerability scanning → web & API testing**.

> ⚠️ **Hanya untuk latihan yang sah di lab ini.** Semua target sengaja dibuat rentan dan hanya berada di network internal tanpa internet. Jangan arahkan tool ke alamat di luar daftar `./lab targets`. Di luar lab, pengujian tanpa otorisasi tertulis adalah akses ilegal (KUHP Pasal 332).

## Tahap dan pemetaan ke pertemuan

| Tahap | Pertemuan | Perintah | Isi | Panduan |
|---|---|---|---|---|
| 1. Recon | P4 Information Gathering & Attack Surface | `./lab up recon` | Kali tools (`recon` di lab, `osint` di internet), DNS `lab.local`, semua target | [docs/01-recon.md](docs/01-recon.md) |
| 2. Vulnerability scanning | P5 Lab 1 | `./lab up greenbone` lalu `./lab up nessus` | Metasploitable2 + Greenbone/OpenVAS + Nessus Essentials | [docs/02-vuln-scan.md](docs/02-vuln-scan.md) |
| 3. Web & API | P6–P7 Lab 2 | `./lab up web` | Juice Shop, DVWA, ZAP (UI di browser), gateway | [docs/03-web.md](docs/03-web.md) |

Jalankan tahap **satu per satu** dan matikan tahap sebelumnya (`./lab down`) agar RAM cukup. Greenbone dan Nessus sebaiknya juga bergantian.

## Mulai cepat

```bash
git clone https://github.com/madzul/sec-lab.git && cd sec-lab
cp .env.example .env          # opsional; ./lab menyalin otomatis
./lab up recon                # atau: make recon
./lab targets                 # daftar target = scope
./lab check                   # pastikan network lab tidak punya internet
./lab shell recon             # masuk ke container recon
./lab down                    # selesai
```

Perintah lain: `./lab recon [ip|cidr] [stage]` (recon otomatis bertahap), `./lab status`, `./lab logs <service>`, `./lab reset` (hapus data DVWA), `./lab purge` (hapus semua volume termasuk feed Greenbone), `./lab gb-password`, `./lab baseline juice|dvwa`, `./lab fullscan juice`. Jalankan `./lab` tanpa argumen untuk daftar lengkap.

## Prasyarat

- Docker Engine atau Docker Desktop dengan Docker Compose v2. Host Linux paling disarankan; di Windows gunakan Docker Desktop + WSL2 dan jalankan `./lab` dari terminal WSL.
- Perkiraan kebutuhan per tahap (jalankan bergantian):

| Tahap | RAM kosong | Disk image/data |
|---|---|---|
| Recon | ±1,5 GB | ±2–3 GB (image recon dibangun sekali) |
| Web | ±2–3 GB (ZAP paling berat) | ±3 GB |
| Greenbone | ±4 GB | belasan GB (feed); cek `docker system df` |
| Nessus | ±4 GB | ±5 GB |

Angka di atas perkiraan; ukur di laptop Anda dengan `docker stats`.

## Arsitektur network

```
host (127.0.0.1 saja)
 ├─ :3000/:8081 ─► gateway ─┐                         edge (internet) ─ osint
 ├─ :8080/:8090 ─► zap ─────┤
 ├─ :9392/:9443 ─► greenbone nginx ─ gvm (internal) ─ ospd-openvas ─┐
 └─ :8834 ─► nessus ────────┤                                       │
                            ▼                                       ▼
   targets 172.30.10.0/24 (internal: true, tanpa internet, tidak terlihat dari host/LAN)
     .2 gateway   .5 recon   .10 metasploitable2   .20 nessus   .21 juice-shop
     .22 dvwa ── dvwa-backend (internal) ── dvwa-db   .30 ospd-openvas   .40 zap   .53 ns1
```

- **targets**: semua target dan tool yang menyentuh target. Tidak punya jalur ke internet maupun LAN.
- **edge**: satu-satunya network dengan internet. Hanya untuk publish UI ke `127.0.0.1`, update scanner, dan container `osint`. Target **tidak** tersambung ke sini.
- **dvwa-backend**: DVWA ↔ MariaDB saja; database tidak terlihat dari container recon.
- **gvm**: komponen internal Greenbone.

`./lab check` menguji isolasi dari dalam network lab: Metasploitable2 harus terjangkau, internet harus tidak terjangkau.

## Dari lab VM ke lab Docker

| | Lab VM (VirtualBox) | Lab Docker (repo ini) |
|---|---|---|
| Network | host-only `192.168.56.0/24` | `targets` `172.30.10.0/24` |
| Kali | VM `.10` | container `recon` `.5` (CLI) + ZAP UI di browser |
| Metasploitable 2 | VM `.20` | container `.10` (image komunitas) |
| Juice Shop | `192.168.56.30:3000` | `juice-shop:3000` / `172.30.10.21:3000` / host `127.0.0.1:3000` |
| DVWA | `192.168.56.30:8080` | `dvwa` / `172.30.10.22` / host `127.0.0.1:8081` |
| ZAP proxy | `127.0.0.1:8080` di Kali | `127.0.0.1:8090` di host |
| Snapshot | snapshot VM | `./lab reset` (data DVWA) atau `down` + `up`; Juice Shop kembali bersih setiap restart |

Perbedaan penting: container berbagi kernel host, sehingga deteksi OS, temuan level OS, dan hasil `nmap -O` terhadap Metasploitable2 tidak sama dengan VM asli. Untuk hasil Lab 1 yang dibandingkan antarmahasiswa, gunakan satu jenis lab yang sama di satu kelas.

## Struktur repo

```
.
├── lab                  # CLI utama
├── Makefile             # pintasan: make recon|web|greenbone|nessus|down|check
├── .env.example         # IP, port, password, tag image
├── compose/
│   ├── base.yml         # nama project + network
│   ├── targets.yml      # Metasploitable2, Juice Shop, DVWA (+DB)
│   ├── recon.yml        # tahap 1: ns1, recon, osint
│   ├── greenbone.yml    # tahap 2a: Greenbone Community Edition
│   ├── nessus.yml       # tahap 2b: Nessus Essentials
│   └── web.yml          # tahap 3: ZAP, gateway
├── recon/Dockerfile     # image tool recon (basis kalilinux/kali-rolling)
├── recon/recon.sh       # skrip recon otomatis bertahap (menolak target di luar lab)
├── recon/output/        # hasil recon (di-ignore git)
├── dns/                 # konfigurasi BIND untuk zona lab.local
├── gateway/nginx.conf   # reverse proxy Juice Shop & DVWA ke 127.0.0.1
├── zap/reports/         # laporan ZAP (di-ignore git)
└── docs/                # panduan per tahap
```

## Catatan image

- `tleemcjr/metasploitable2` adalah image komunitas, bukan rilis resmi Rapid7. Untuk satu kelas, pin ke digest yang sama (`MSF2_TAG`).
- Image lain berasal dari sumber resmi proyeknya: Kali (`kalilinux/kali-rolling`), Juice Shop (`bkimminich/juice-shop`), DVWA (`ghcr.io/digininja/dvwa`), ZAP (`ghcr.io/zaproxy/zaproxy`), Greenbone (`registry.community.greenbone.net`), Nessus (`tenable/nessus`), BIND (`ubuntu/bind9`).
- Pin tag image di `.env` agar hasil lab satu kelas bisa dibandingkan.
