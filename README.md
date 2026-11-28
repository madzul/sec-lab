# sec-lab: Lab KS-304 Penetration Testing & Vulnerability Assessment

Lab latihan berbasis Docker untuk mata kuliah KS-304 (Magister Teknik Informatika, Pascasarjana UNLA). Satu lingkungan dengan tiga tahap yang mengikuti alur perkuliahan: **recon → vulnerability scanning → web & API testing**. Semua target berada di network internal tanpa internet, dan semua UI hanya terbuka di `127.0.0.1`.

> ⚠️ **Hanya untuk latihan yang sah di lab ini.** Semua target sengaja dibuat rentan. Jangan arahkan tool ke alamat di luar daftar `./lab targets`, jangan ubah konfigurasi network agar target bisa diakses dari LAN/internet, dan jangan gunakan teknik dari lab ini ke sistem lain tanpa otorisasi tertulis. Di luar lab, pengujian tanpa izin adalah akses ilegal (KUHP Pasal 332).

## Daftar isi

1. [Tahap dan pemetaan ke pertemuan](#tahap-dan-pemetaan-ke-pertemuan)
2. [Prasyarat](#prasyarat)
3. [Mulai cepat](#mulai-cepat)
4. [Perintah `./lab` dan `make`](#perintah-lab-dan-make)
5. [Layanan, alamat, dan kredensial](#layanan-alamat-dan-kredensial)
6. [Arsitektur network](#arsitektur-network)
7. [Tahap 1: Recon](#tahap-1-recon-p4)
8. [Tahap 2: Vulnerability scanning](#tahap-2-vulnerability-scanning-p5)
9. [Tahap 3: Web & API](#tahap-3-web--api-p6p7)
10. [Konfigurasi `.env`](#konfigurasi-env)
11. [Data, reset, dan hasil kerja](#data-reset-dan-hasil-kerja)
12. [Keamanan dan scope](#keamanan-dan-scope)
13. [Dari lab VM ke lab Docker](#dari-lab-vm-ke-lab-docker)
14. [Keterbatasan](#keterbatasan)
15. [Struktur repo](#struktur-repo)
16. [Sumber image](#sumber-image)
17. [Troubleshooting](#troubleshooting)

## Tahap dan pemetaan ke pertemuan

| Tahap | Pertemuan | Perintah | Isi | Panduan lengkap |
|---|---|---|---|---|
| 1. Recon | P4 Information Gathering & Attack Surface | `./lab up recon` | Container `recon` (lab) dan `osint` (internet), DNS `lab.local`, skrip recon bertahap, semua target | [docs/01-recon.md](docs/01-recon.md) |
| 2. Vulnerability scanning | P5 Lab 1 | `./lab up greenbone`, lalu `./lab up nessus` | Metasploitable2 + Greenbone/OpenVAS + Nessus Essentials | [docs/02-vuln-scan.md](docs/02-vuln-scan.md) |
| 3. Web & API | P6–P7 Lab 2 | `./lab up web` | Juice Shop, DVWA, ZAP (UI di browser), gateway | [docs/03-web.md](docs/03-web.md) |

Jalankan tahap **satu per satu** dan matikan tahap sebelumnya dengan `./lab down` agar RAM cukup. Greenbone dan Nessus sebaiknya juga bergantian.

## Prasyarat

- **Docker Engine** atau **Docker Desktop** dengan **Docker Compose v2** (`docker compose version`).
- **Shell bash** untuk menjalankan `./lab`. Linux dan macOS sudah tersedia; di Windows gunakan Docker Desktop + WSL2 dan jalankan dari terminal WSL.
- **Internet saat pertama kali** `up` untuk mengunduh image dan membangun image recon. Setelah itu target tetap berjalan tanpa internet.
- **Kode aktivasi Nessus Essentials** (gratis) bila memakai Nessus.

Perkiraan kebutuhan per tahap (jalankan bergantian; ukur sendiri dengan `docker stats` dan `docker system df`):

| Tahap | RAM kosong | Disk image/data |
|---|---|---|
| Recon | ±1,5 GB | ±2–3 GB (image recon dibangun sekali) |
| Web | ±2–3 GB (ZAP paling berat) | ±3 GB |
| Greenbone | ±4 GB | belasan GB (feed) |
| Nessus | ±4 GB | ±5 GB |

Host Linux paling disarankan. Di Docker Desktop (macOS/Windows) semua tahap tetap bisa berjalan, tetapi Greenbone lebih lambat. Di host ARM (Mac Apple Silicon, Linux arm64), Metasploitable2 hanya tersedia untuk x86 sehingga dijalankan lewat emulasi (`platform: linux/amd64`) dan lebih lambat:

- **Docker Desktop (macOS):** emulasi sudah tersedia. Bila Metasploitable2 langsung berhenti atau layanannya tidak jalan, coba matikan *Settings → General → Use Rosetta for x86_64/amd64 emulation* agar Docker memakai QEMU, lalu `./lab down` dan `./lab up` lagi.
- **Linux arm64:** pasang emulasi sekali dengan `docker run --privileged --rm tonistiigi/binfmt --install amd64`.

## Mulai cepat

```bash
git clone https://github.com/madzul/sec-lab.git && cd sec-lab
cp .env.example .env          # opsional; ./lab menyalin otomatis saat pertama dijalankan
./lab up recon                # tahap 1 (atau: make recon)
./lab targets                 # daftar target = scope
./lab check                   # pastikan network lab tidak punya internet
./lab recon                   # recon otomatis ke Metasploitable2
./lab shell recon             # masuk ke container recon untuk latihan manual
./lab down                    # selesai
```

## Perintah `./lab` dan `make`

| Perintah | Fungsi |
|---|---|
| `./lab up <stage>` | Menjalankan tahap: `recon`, `web`, `greenbone`, `nessus`, `scan` (Greenbone + Nessus), atau `all`. Image recon dibangun otomatis bila belum ada. |
| `./lab down` | Menghentikan semua container. Data (database DVWA, feed Greenbone) tetap disimpan. |
| `./lab reset` | Menghentikan lab dan menghapus data target (database DVWA). Feed Greenbone tetap. |
| `./lab purge` | Menghapus **semua** volume, termasuk feed Greenbone (harus diunduh dan dimuat ulang). Meminta konfirmasi `ya`. |
| `./lab status` | Daftar container dan statusnya. |
| `./lab logs [service]` | Mengikuti log, misalnya `./lab logs gvmd`. |
| `./lab targets` | Daftar target lab beserta IP dan nama DNS (scope). |
| `./lab check` | Uji isolasi dari container recon: Metasploitable2 harus terjangkau, internet harus tidak. |
| `./lab recon [ip\|cidr] [stage]` | Recon otomatis bertahap. Default: Metasploitable2, semua stage. Menolak target di luar subnet lab. |
| `./lab shell recon` / `./lab shell osint` | Masuk ke container recon (lab, tanpa internet) atau osint (internet, tanpa lab). |
| `./lab gb-password` | Mengganti password `admin` Greenbone (atau pakai `GSA_ADMIN_PASSWORD` di `.env`). |
| `./lab baseline juice\|dvwa` | ZAP baseline scan (passive) dari CLI; laporan ke `zap/reports/`. |
| `./lab fullscan juice` | ZAP full scan (spider + active scan) dari CLI. |

Pintasan `make`: `make recon`, `make web`, `make greenbone`, `make nessus`, `make scan`, `make all`, `make down`, `make reset`, `make status`, `make targets`, `make check`. `make` tanpa argumen menampilkan bantuan.

## Layanan, alamat, dan kredensial

| Layanan | Tahap | IP di network lab | Nama DNS / service | Akses dari host | Kredensial |
|---|---|---|---|---|---|
| Metasploitable2 | recon, greenbone, nessus | `172.30.10.10` | `legacy.lab.local` (juga `mail`, `ftp`, `intranet`), `metasploitable2` | — | `msfadmin` / `msfadmin` |
| OWASP Juice Shop | recon, web | `172.30.10.21` | `www.lab.local`, `shop.lab.local`, `juice-shop` | http://127.0.0.1:3000 (gateway) | Daftar akun sendiri |
| DVWA | recon, web | `172.30.10.22` | `dvwa.lab.local`, `dev.lab.local`, `dvwa` | http://127.0.0.1:8081 (gateway) | `admin` / `password` |
| DVWA database (MariaDB) | recon, web | network `dvwa-backend` | `dvwa-db` | — | dari `.env` |
| DNS `ns1` (BIND) | recon | `172.30.10.53` | `ns1.lab.local` | — | — |
| Container `recon` | recon | `172.30.10.5` | — | `./lab shell recon` | root |
| Container `osint` | recon | network `edge` | — | `./lab shell osint` | root |
| Gateway (nginx) | web | `172.30.10.2` | `gateway` | port 3000, 8081 | — |
| ZAP (Webswing) | web | `172.30.10.40` | `zap` | UI http://127.0.0.1:8080/zap/, proxy `127.0.0.1:8090` | tanpa login |
| Nessus Essentials | nessus | `172.30.10.20` | `nessus` | https://127.0.0.1:8834 | dari `.env` (`NESSUS_USERNAME`/`NESSUS_PASSWORD`) |
| Greenbone scanner (`ospd-openvas`) | greenbone | `172.30.10.30` | — | — | — |
| Greenbone web (GSA) | greenbone | network `gvm` | — | http://127.0.0.1:9392 (HTTPS: 9443) | `admin` / `admin` → ganti dengan `./lab gb-password` |

Nama `*.lab.local` dikenali di container `recon` (resolver-nya `ns1`). Nama service (`juice-shop`, `dvwa`) dikenali oleh semua container di network lab, termasuk ZAP.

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

| Network | Internet | Isi | Fungsi |
|---|---|---|---|
| `targets` | Tidak | Semua target, `recon`, scanner, ZAP, gateway, `ns1` | Network lab; tidak bisa dijangkau dari host atau LAN |
| `dvwa-backend` | Tidak | DVWA, MariaDB | Database DVWA tidak terlihat dari container recon |
| `gvm` | Tidak | Komponen internal Greenbone | Feed datang sebagai image, tidak perlu internet saat berjalan |
| `edge` | Ya | Gateway, ZAP, nginx Greenbone, Nessus, `osint` | Publish UI ke `127.0.0.1`, update scanner, OSINT. **Target tidak tersambung ke sini.** |

Gateway, ZAP, dan Nessus tersambung ke `targets` dan `edge`, tetapi tidak meneruskan trafik (bukan router), sehingga target tetap tanpa jalur ke internet.

## Tahap 1: Recon (P4)

```bash
./lab up recon
```

- **Dua container dari image yang sama** (basis `kalilinux/kali-rolling`):
  - `recon`: hanya di network lab, tanpa internet, untuk **recon aktif**.
  - `osint`: hanya di internet, tanpa akses lab, untuk **recon pasif** dari sumber publik.
- **Tool di dalamnya:** `nmap`, `ncat`, `masscan`, `arp-scan`, `netdiscover`, `fping`, `whatweb`, `nikto`, `gobuster`, `dirb`, `smbclient`, `smbmap`, `enum4linux`, `nbtscan`, `onesixtyone`, `snmpwalk`, `nc`, `curl`, `dig`, `whois`, `tcpdump`, `xsltproc`, `jq`.
- **DNS `ns1`** melayani zona fiktif `lab.local`. Zona ini **sengaja** mengizinkan zone transfer (AXFR) sebagai bahan latihan; zona reverse menolaknya sebagai pembanding.
- **Recon otomatis bertahap** dengan `./lab recon [ip|cidr] [stage]`:

| Stage | Isi | File hasil di `recon/output/<ip>/` |
|---|---|---|
| `discovery` | ARP scan + ping sweep (ICMP, TCP SYN/ACK) | `01-*` |
| `ports` | Semua port TCP (`-p-`) + top 50 UDP | `02-ports-*` |
| `services` | Versi servis, OS fingerprint, NSE default (`-sV -sC -O`), laporan HTML | `03-services.*` |
| `web` | `whatweb`, `gobuster`, `nikto` di port 80, 3000, 8080, 8180 yang terbuka | `04-*` |
| `smb` | `nbtscan`, share anonim, `smbmap`, `enum4linux`, NSE SMB | `05-*` |
| `misc` | Banner grabbing, FTP anonim, SMTP, MySQL, VNC, SNMP community | `06-*` |
| `summary` | Ringkasan port, servis, OS, dan template catatan analis | `00-SUMMARY.md` |

Target subnet (`./lab recon 172.30.10.0/24`) menjalankan discovery lalu recon per host, dengan melewati infrastruktur lab (gateway, Nessus, OpenVAS, ZAP, ns1, dan container recon sendiri). Recon penuh ke Metasploitable2 memakan ±10–20 menit.

Latihan manual P4 (recon pasif, DNS enumeration, host discovery, port scanning, web fingerprinting, peta permukaan serangan) ada di [docs/01-recon.md](docs/01-recon.md).

## Tahap 2: Vulnerability scanning (P5)

```bash
./lab up greenbone     # Metasploitable2 + Greenbone
./lab down
./lab up nessus        # Metasploitable2 + Nessus (isi kode aktivasi di .env dulu)
```

- **Target:** Metasploitable2 `172.30.10.10` saja.
- **Greenbone Community Edition:** diadaptasi dari compose resmi Greenbone (`FEED_RELEASE` 24.10). Setelah image feed terunduh, gvmd masih perlu memuat feed ke database; tunggu sampai **Administration → Feed Status** menunjukkan *Current* sebelum scan.
- **Nessus Essentials:**
  - dibatasi **5 IP**;
  - **tidak punya fitur report dan export**, jadi laporan Lab 1 untuk Nessus disusun manual dari tampilan hasil;
  - download plugin pertama bisa 15–60 menit.
- **Perbandingan:** bandingkan per CVE dan skor CVSS beserta vektornya, bukan label severity masing-masing vendor.

Langkah lengkap, scan terautentikasi, dan troubleshooting scanner ada di [docs/02-vuln-scan.md](docs/02-vuln-scan.md).

## Tahap 3: Web & API (P6–P7)

```bash
./lab up web
```

- **Cara yang disarankan:** semua trafik lewat ZAP. Buka ZAP UI di http://127.0.0.1:8080/zap/, set browser proxy ke `127.0.0.1:8090`, lalu buka `http://juice-shop:3000` atau `http://dvwa`.
- **Tanpa ZAP:** buka langsung lewat gateway di http://127.0.0.1:3000 (Juice Shop) dan http://127.0.0.1:8081 (DVWA).
- **DVWA pertama kali:** buka `setup.php`, klik **Create / Reset Database**, lalu login. Level awal dari `DVWA_SECURITY_LEVEL`.
- **Scan dari CLI:** `./lab baseline juice`, `./lab baseline dvwa`, `./lab fullscan juice`. Laporan HTML dan JSON tersimpan di `zap/reports/`.

Context ZAP, login DVWA (form-based authentication), pengecualian `logout.php`/`setup.php`, dan troubleshooting ada di [docs/03-web.md](docs/03-web.md).

## Konfigurasi `.env`

`./lab` menyalin `.env.example` ke `.env` bila belum ada. Variabel yang tersedia:

| Kelompok | Variabel | Default |
|---|---|---|
| Network lab | `LAB_SUBNET`, `GATEWAY_IP`, `RECON_IP`, `MSF2_IP`, `NESSUS_IP`, `JUICESHOP_IP`, `DVWA_IP`, `OPENVAS_IP`, `ZAP_IP`, `NS1_IP` | `172.30.10.0/24`, `.2`, `.5`, `.10`, `.20`, `.21`, `.22`, `.30`, `.40`, `.53` |
| Port UI di host | `JUICESHOP_PORT`, `DVWA_PORT`, `ZAP_WEBSWING_PORT`, `ZAP_PROXY_PORT`, `GSA_PORT`, `GSA_HTTPS_PORT`, `NESSUS_PORT` | `3000`, `8081`, `8080`, `8090`, `9392`, `9443`, `8834` |
| DVWA | `DVWA_DB_PASSWORD`, `DVWA_DB_ROOT_PASSWORD`, `DVWA_SECURITY_LEVEL` | `p@ssw0rd`, `dvwa-root`, `low` |
| Greenbone | `GSA_ADMIN_PASSWORD` | kosong (ditanyakan oleh `./lab gb-password`) |
| Nessus | `NESSUS_ACTIVATION_CODE`, `NESSUS_USERNAME`, `NESSUS_PASSWORD`, `NESSUS_AUTO_UPDATE` | kosong, `admin`, kosong, `all` |
| Platform | `MSF2_PLATFORM` | `linux/amd64` |
| Tag image | `JUICESHOP_TAG`, `DVWA_TAG`, `MARIADB_TAG`, `ZAP_TAG`, `NGINX_TAG`, `BIND9_TAG`, `MSF2_TAG`, `NESSUS_TAG`, `GB_TAG` | `latest`, `latest`, `10`, `stable`, `stable-alpine`, `latest`, `latest`, `latest-ubuntu`, `stable` |

Jika subnet bentrok dengan network lain di laptop, ubah `LAB_SUBNET` **dan** semua `*_IP` ke subnet baru, lalu sesuaikan alamat di `dns/db.lab.local` dan `dns/db.172.30.10`. Untuk satu kelas, pin tag image ke versi atau digest yang sama agar hasil lab bisa dibandingkan.

## Data, reset, dan hasil kerja

| Data | Lokasi | Terhapus oleh |
|---|---|---|
| Database DVWA | volume `seclab_dvwa-db` | `./lab reset`, `./lab purge` |
| Feed dan database Greenbone | volume `seclab_*_vol` | `./lab purge` |
| Aktivasi dan plugin Nessus | di dalam container `seclab-nessus` | `./lab down` (container dibuat ulang saat `up`; Nessus aktivasi ulang) |
| Data Juice Shop | di dalam container | Setiap container dibuat ulang (`down` lalu `up`) |
| Hasil recon | `recon/output/` di host | Tidak pernah dihapus oleh `./lab` |
| Laporan ZAP | `zap/reports/` di host | Tidak pernah dihapus oleh `./lab` |

`recon/output/` dan `zap/reports/` tidak ikut ke git (`.gitignore`). Untuk jeda Nessus tanpa aktivasi ulang: `docker stop seclab-nessus` lalu `docker start seclab-nessus`.

## Keamanan dan scope

- **Scope** adalah daftar `./lab targets`. Alamat lain, termasuk infrastruktur lab (gateway, ZAP, scanner, ns1), bukan target latihan.
- **Isolasi:** target hanya di network internal. Jalankan `./lab check` setelah `up`; hasil `[BAHAYA]` berarti konfigurasi network berubah dan lab harus dihentikan.
- **UI** hanya di-publish di `127.0.0.1`, tidak di semua interface. Jangan ubah ke `0.0.0.0`.
- **Nessus** tersambung ke internet untuk aktivasi dan plugin. Dari UI Nessus tetap hanya boleh memasukkan target lab.
- **Container `osint`** punya internet tetapi tidak punya akses lab. Gunakan hanya untuk informasi publik tentang domain yang diizinkan dosen.
- **Konfigurasi rentan yang disengaja:** zone transfer di `lab.local`, kredensial default target, dan aplikasi rentan. Jangan menyalin konfigurasi ini ke sistem nyata.
- **Target tidak menyala otomatis** saat Docker dihidupkan (`restart: "no"`); hanya scanner yang memakai kebijakan restart.

## Dari lab VM ke lab Docker

| | Lab VM (VirtualBox) | Lab Docker (repo ini) |
|---|---|---|
| Network | host-only `192.168.56.0/24` | `targets` `172.30.10.0/24` |
| Kali | VM `.10` | Container `recon` `.5` (CLI) + ZAP UI di browser |
| Metasploitable 2 | VM `.20` | Container `.10` (image komunitas) |
| Juice Shop | `192.168.56.30:3000` | `juice-shop:3000` / `172.30.10.21:3000` / host `127.0.0.1:3000` |
| DVWA | `192.168.56.30:8080` | `dvwa` / `172.30.10.22` / host `127.0.0.1:8081` |
| ZAP proxy | `127.0.0.1:8080` di Kali | `127.0.0.1:8090` di host |
| Context ZAP | `http://192\.168\.56\.30:3000.*` | `http://juice-shop:3000.*` |
| Snapshot | Snapshot VM | `./lab reset` (DVWA) atau `down` + `up`; Juice Shop selalu bersih setelah dibuat ulang |

## Keterbatasan

- **Metasploitable2 di container memakai kernel host.** Deteksi OS (`nmap -O`), temuan level OS/kernel, dan sebagian layanan bisa berbeda dari VM Metasploitable 2 asli. Catat ini di laporan; untuk hasil yang dibandingkan antarmahasiswa, pakai satu jenis lab yang sama dalam satu kelas.
- **Image Metasploitable2 adalah image komunitas** (`tleemcjr/metasploitable2`), bukan rilis resmi Rapid7. Pin ke digest yang sama.
- **ZAP berjalan sebagai UI di browser** (Webswing), bukan aplikasi desktop di Kali.
- **Greenbone membutuhkan waktu** untuk memuat feed setelah start pertama; jangan scan sebelum feed *Current*.

## Struktur repo

```
.
├── lab                  # CLI utama (bash)
├── Makefile             # pintasan make
├── .env.example         # IP, port, password, tag image
├── compose/
│   ├── base.yml         # nama project + semua network
│   ├── targets.yml      # Metasploitable2, Juice Shop, DVWA (+MariaDB)
│   ├── recon.yml        # tahap 1: ns1, recon, osint
│   ├── greenbone.yml    # tahap 2a: Greenbone Community Edition
│   ├── nessus.yml       # tahap 2b: Nessus Essentials
│   └── web.yml          # tahap 3: ZAP, gateway
├── recon/
│   ├── Dockerfile       # image tool recon (basis kalilinux/kali-rolling)
│   ├── recon.sh         # skrip recon otomatis bertahap
│   └── output/          # hasil recon (di-ignore git)
├── dns/
│   ├── named.conf       # konfigurasi BIND (zone transfer lab.local diizinkan)
│   ├── db.lab.local     # zona lab.local
│   └── db.172.30.10     # zona reverse
├── gateway/nginx.conf   # reverse proxy Juice Shop & DVWA ke 127.0.0.1
├── zap/reports/         # laporan ZAP (di-ignore git)
└── docs/
    ├── 01-recon.md      # tahap 1 + latihan P4
    ├── 02-vuln-scan.md  # tahap 2 (Greenbone, Nessus)
    └── 03-web.md        # tahap 3 (ZAP, Juice Shop, DVWA)
```

`./lab` menggabungkan semua file di `compose/` dengan `docker compose --project-directory . -f compose/base.yml -f ...` dan memilih layanan lewat compose profiles (`recon`, `web`, `greenbone`, `nessus`, `all`).

## Sumber image

| Image | Sumber |
|---|---|
| `kalilinux/kali-rolling` | Resmi Kali Linux (basis image recon) |
| `bkimminich/juice-shop` | Resmi OWASP Juice Shop |
| `ghcr.io/digininja/dvwa` | Resmi DVWA |
| `mariadb` | Docker Official Image |
| `ghcr.io/zaproxy/zaproxy` | Resmi ZAP |
| `nginx` | Docker Official Image |
| `ubuntu/bind9` | Canonical |
| `registry.community.greenbone.net/community/*` | Resmi Greenbone |
| `tenable/nessus` | Resmi Tenable |
| `tleemcjr/metasploitable2` | Komunitas (bukan Rapid7) |

## Troubleshooting

| Gejala | Penyebab dan solusi |
|---|---|
| `Pool overlaps with other one on this address space` | Subnet bentrok; ubah `LAB_SUBNET`, semua `*_IP`, dan zona DNS |
| Port sudah dipakai | Ubah port di `.env`, lalu `./lab up <stage>` lagi |
| `Container recon belum jalan` | Jalankan `./lab up recon` dulu |
| `./lab check` menampilkan `[BAHAYA]` | Network lab punya internet; hentikan lab (`./lab down`) dan periksa perubahan di `compose/` |
| Nama `*.lab.local` tidak dikenali | Hanya dikenali di container `recon`; dari ZAP gunakan nama service (`juice-shop`, `dvwa`) |
| DVWA "Could not connect to database" | Tunggu MariaDB sehat beberapa detik, lalu muat ulang `setup.php` |
| ZAP UI kosong atau lambat | Tunggu ±1 menit; cek `./lab logs zap`; tambah RAM untuk Docker |
| Laporan ZAP tidak tertulis | `chmod 777 zap/reports` (`./lab` sudah melakukannya) |
| GSA "service is not responding" / scan 0 hasil | gvmd masih memuat feed; cek `./lab logs gvmd` dan Feed Status; set Alive Test `Consider Alive` |
| Nessus macet di *Initializing* | Cek internet host dan `./lab logs nessus` |
| Kode aktivasi Nessus ditolak | Container dibuat ulang dan aktivasi ulang; reset kode di akun Tenable |
| Metasploitable2 tidak merespons | Beri waktu ±30 detik setelah start (lebih lama di host ARM); cek `./lab logs metasploitable2` |
| `platform (linux/amd64) does not match the detected host platform` | Host ARM; lihat bagian Prasyarat tentang emulasi |
| Metasploitable2 langsung `Exited` di host ARM | Emulasi belum tersedia atau tidak cocok; lihat bagian Prasyarat (Rosetta/QEMU) |

Panduan per tahap di `docs/` memuat troubleshooting yang lebih rinci.
