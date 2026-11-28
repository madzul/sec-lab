# Vuln Scan Lab: Recon + Metasploitable2 + Greenbone/OpenVAS + Nessus

Lab latihan vulnerability scanning lokal berbasis Docker. Metasploitable2 hanya ada di network internal tanpa internet dan tanpa port ke host. UI Greenbone dan Nessus hanya di-bind ke `127.0.0.1`.

> ⚠️ **Hanya untuk latihan lokal yang sah.** Metasploitable2 sengaja dibuat sangat rentan. Jangan expose ke jaringan publik/LAN, dan jangan scan sistem yang bukan milik Anda atau tanpa izin tertulis.

## Isi

| Service | Image | Akses | Profile |
|---|---|---|---|
| Metasploitable2 (target) | `tleemcjr/metasploitable2` | `172.30.10.10` (internal saja) | selalu jalan |
| Recon box (Kali) | build lokal dari `recon/Dockerfile` | `172.30.10.40`, lewat `./scripts/lab.sh recon` / `shell` | `recon` |
| Greenbone / OpenVAS (GSA) | `registry.community.greenbone.net/community/*` | http://127.0.0.1:9392 | `greenbone` |
| Nessus Essentials | `tenable/nessus:latest-ubuntu` | https://127.0.0.1:8834 | `nessus` |

Greenbone dan Nessus memakai [compose profiles](https://docs.docker.com/compose/how-tos/profiles/), jadi bisa dijalankan sendiri-sendiri. Keduanya cukup berat.

## Prasyarat

- Docker Engine / Docker Desktop dengan Docker Compose v2
- Linux host paling disarankan (Greenbone butuh `NET_RAW`/`NET_ADMIN`; di Docker Desktop macOS/Windows biasanya tetap jalan, tapi lebih lambat)
- RAM kosong: Metasploitable ±512 MB, recon box ±512 MB (image ±2 GB), Greenbone ±4 GB, Nessus ±4 GB. Disk: Greenbone ±10 GB, Nessus ±5 GB
- Untuk Nessus: **activation code Nessus Essentials** (gratis, daftar di https://www.tenable.com/products/nessus/nessus-essentials). Essentials dibatasi 16 IP.

## Setup

```bash
cd vuln-scan-lab
cp .env.example .env
# Untuk Nessus, isi NESSUS_ACTIVATION_CODE dan NESSUS_PASSWORD di .env

./scripts/lab.sh up              # hanya Metasploitable2
./scripts/lab.sh up recon        # Metasploitable2 + recon box
./scripts/lab.sh up greenbone    # Metasploitable2 + Greenbone
./scripts/lab.sh up nessus       # Metasploitable2 + Nessus
./scripts/lab.sh up all          # semuanya
```

Atau lewat `make`: `make up`, `make up-recon`, `make recon`, `make up-greenbone`, `make up-nessus`, `make up-all`.

Lainnya: `./scripts/lab.sh status`, `./scripts/lab.sh logs <service>`, `./scripts/lab.sh down`. Reset total (hapus semua volume, termasuk feed Greenbone yang sudah tersinkron): `./scripts/lab.sh reset`.

## Kredensial default

| Aplikasi | Username | Password | Catatan |
|---|---|---|---|
| Metasploitable2 | `msfadmin` | `msfadmin` | Banyak akun/servis lemah lain, itu inti latihannya. |
| Greenbone (GSA) | `admin` | `admin` | Segera ganti: `./scripts/lab.sh gb-password` (atau isi `GSA_ADMIN_PASSWORD` di `.env`). |
| Nessus | dari `.env` (`NESSUS_USERNAME`) | dari `.env` (`NESSUS_PASSWORD`) | Dibuat otomatis saat container pertama kali start. |

## Arsitektur jaringan

```
host (127.0.0.1 saja)
  ├─ :9392/:9443 ─► nginx (GSA) ─┐
  │                              └─ gvm (internal) ─ gvmd, pg-gvm, redis, openvasd, feed data
  │                                     │
  │                                ospd-openvas (scanner) 172.30.10.30 ─┐
  └─ :8834 ─► nessus 172.30.10.20 ──────────────────────────────────────┤ lab-targets (internal: true)
                │                                                       └─ metasploitable2 172.30.10.10
                └─ lab-edge (keluar internet: aktivasi & plugin Nessus)
```

- `lab-targets` (`internal: true`): Metasploitable2 dan kedua scanner. Tanpa jalur ke internet, tidak bisa diakses dari LAN.
- `gvm` (`internal: true`): komponen internal Greenbone. Feed (NVT, SCAP, CERT) dikirim lewat image Docker, jadi tidak perlu internet saat runtime.
- `lab-edge`: bridge biasa untuk publish UI ke `127.0.0.1`, dan agar Nessus bisa aktivasi + download plugin. Metasploitable2 **tidak** terhubung ke sini.

IP tetap bisa diubah di `.env` (`LAB_SUBNET`, `MSF2_IP`, dst.).

## Alur latihan

Lab ini mengikuti urutan tahap pentest yang umum (mis. PTES / NIST SP 800-115):

1. **Recon / information gathering** dengan recon box (bagian berikut)
2. **Vulnerability analysis** dengan Greenbone dan Nessus, memakai hasil recon untuk menentukan target, port, dan credential
3. Validasi temuan, lalu pelaporan (exploitation belum termasuk di lab ini)

## Tahap 1: Recon

Recon box adalah container Kali yang di-build sekali (butuh internet saat build), lalu **hanya** terhubung ke `lab-targets`. Tidak punya akses internet dan tidak punya port ke host. Skrip `recon` menolak target di luar `LAB_SUBNET`.

Tools di dalamnya: `nmap`, `masscan`, `arp-scan`, `netdiscover`, `fping`, `whatweb`, `nikto`, `gobuster`, `dirb`, `smbclient`, `smbmap`, `enum4linux`, `nbtscan`, `onesixtyone`, `snmpwalk`, `nc`, `curl`, `dig`.

### Recon otomatis bertahap

```bash
./scripts/lab.sh recon                        # semua stage ke Metasploitable2 (172.30.10.10)
./scripts/lab.sh recon 172.30.10.0/24         # discovery satu subnet, lalu recon tiap host hidup
./scripts/lab.sh recon 172.30.10.10 ports     # hanya satu stage
```

| Stage | Isi | File hasil (`recon/output/<ip>/`) |
|---|---|---|
| `discovery` | ARP scan + ping sweep (ICMP, TCP SYN/ACK) | `01-*` |
| `ports` | Semua port TCP (`-p-`) + top 50 UDP | `02-ports-*` |
| `services` | Versi servis, OS fingerprint, NSE default (`-sV -sC -O`), laporan HTML | `03-services.*` |
| `web` | `whatweb`, `gobuster`, `nikto` di port HTTP yang terbuka | `04-*` |
| `smb` | `nbtscan`, share anonim, `smbmap`, `enum4linux`, NSE SMB | `05-*` |
| `misc` | Banner grabbing tiap port, FTP anonim, SMTP, MySQL, VNC, SNMP community | `06-*` |
| `summary` | Ringkasan port, servis, OS, dan template catatan analis | `00-SUMMARY.md` |

Stage `services` dan seterusnya memakai port dari stage `ports`, jadi urutannya penting kalau dijalankan satu per satu. Recon penuh ke Metasploitable2 makan ±10 sampai 20 menit (nikto paling lama).

### Recon manual

```bash
./scripts/lab.sh shell          # masuk ke recon box
nmap -sV -p21,22,139,445 172.30.10.10
enum4linux -U 172.30.10.10
```

Hasil yang disimpan di `/recon/output` muncul di `recon/output/` di host.

### Recon pasif

Recon pasif (OSINT: WHOIS, DNS publik, search engine, sertifikat, dsb.) tidak relevan untuk target lab yang terisolasi, dan recon box sengaja tidak punya internet. Untuk latihan, anggap banner, halaman web, dan share SMB yang terbaca tanpa login sebagai "informasi yang bocor". Lakukan OSINT terhadap organisasi nyata hanya bila ada izin dan scope tertulis.

### Dari recon ke vulnerability scan

- Pakai daftar port dari `02-ports-tcp` sebagai port list custom di Greenbone/Nessus supaya scan lebih cepat dan tidak melewatkan port non-standar.
- Credential yang ditemukan saat recon (mis. dari `enum4linux` atau banner) bisa dipakai untuk scan terautentikasi.
- Cocokkan versi servis di `00-SUMMARY.md` dengan temuan scanner: mana yang terdeteksi recon tapi tidak dilaporkan scanner, dan sebaliknya.

## Tahap 2: Scan dengan Greenbone / OpenVAS

1. `./scripts/lab.sh up greenbone`, lalu tunggu. Sinkronisasi feed pertama (NVT, SCAP, CERT) bisa **30 menit atau lebih**. Pantau dengan `./scripts/lab.sh logs gvmd`.
2. Buka http://127.0.0.1:9392, login `admin` / `admin`, lalu ganti password (`./scripts/lab.sh gb-password`).
3. Cek **Administration → Feed Status**. Tunggu semua feed berstatus *Current* sebelum scan, kalau tidak hasilnya kosong atau error "Failed to find config".
4. **Configuration → Port Lists**: pakai *All IANA assigned TCP* (atau *All TCP and Nmap top 100 UDP*).
5. **Configuration → Targets → New Target**: Hosts `172.30.10.10`, pilih port list di atas, *Alive Test*: `Consider Alive` (ICMP kadang tidak dapat balasan di container).
6. **Scans → Tasks → New Task**: target tadi, scanner *OpenVAS Default*, scan config *Full and fast*. Klik **Start**.
7. Hasil ada di **Scans → Reports**. Export PDF/XML lewat ikon download.

Opsional: scan terautentikasi (SSH) dengan credential `msfadmin` / `msfadmin` di **Configuration → Credentials**, lalu pasang di target untuk hasil Local Security Checks yang jauh lebih lengkap.

## Tahap 2: Scan dengan Nessus Essentials

1. Isi `NESSUS_ACTIVATION_CODE` dan `NESSUS_PASSWORD` di `.env`, lalu `./scripts/lab.sh up nessus`.
2. Buka https://127.0.0.1:8834 (sertifikat self-signed, terima warning-nya). Tunggu proses *Initializing / Downloading plugins* selesai, bisa **15 sampai 60 menit**. Pantau dengan `./scripts/lab.sh logs nessus`.
3. Login dengan username/password dari `.env`.
4. **New Scan → Basic Network Scan**, Targets `172.30.10.10`. Untuk hasil lebih dalam, isi tab **Credentials → SSH** dengan `msfadmin` / `msfadmin`.
5. **Launch**, lalu lihat hasil di tab *Vulnerabilities*. Export lewat **Report**.

> Penting: aktivasi Nessus tersimpan di dalam container. Gunakan `./scripts/lab.sh down` / `up` (container dihapus lalu dibuat lagi) dengan hati-hati: setelah container dibuat ulang, Nessus akan aktivasi ulang dengan kode yang sama. Kalau Tenable menolak kode ("already used"), reset kode di akun Tenable Anda atau minta kode baru. Untuk sekadar mematikan sementara, pakai `docker compose --profile nessus stop nessus` lalu `start nessus`.

## Bandingkan hasil

Metasploitable2 bagus untuk membandingkan scanner. Temuan yang biasanya muncul di keduanya: vsftpd 2.3.4 backdoor, UnrealIRCd backdoor, distccd RCE, Samba `usermap_script`, Java RMI, VNC password lemah, bind shell di port 1524, PHP-CGI argument injection, dan banyak servis usang lainnya. Coba catat mana yang ditemukan Greenbone saja, Nessus saja, atau keduanya, dan bedanya scan tanpa vs dengan credential.

## Kustomisasi

- Port UI, IP, subnet, dan tag image di `.env`. Pin tag image untuk lab yang reproducible.
- `FEED_RELEASE` Greenbone di-hardcode `24.10` sesuai compose resmi Greenbone. Jika Greenbone merilis versi feed baru, sesuaikan dengan [compose resmi Greenbone](https://github.com/greenbone/docs/blob/main/src/_static/compose.yaml).

## Troubleshooting

- **Subnet bentrok** (`Pool overlaps with other one on this address space`): ganti `LAB_SUBNET` dan IP-IP di `.env` ke subnet lain, misalnya `172.31.50.0/24`.
- **Port 9392/9443/8834 sudah dipakai**: ganti port di `.env`.
- **GSA "Greenbone Vulnerability Manager service is not responding"**: gvmd masih memuat feed. Tunggu, cek `./scripts/lab.sh logs gvmd`.
- **Scan Greenbone langsung selesai 0 hasil / host dianggap mati**: set *Alive Test* ke `Consider Alive`, dan pastikan feed sudah *Current*.
- **Nessus macet di "Initializing"**: cek koneksi internet host (Nessus butuh `plugins.nessus.org`), lalu `./scripts/lab.sh logs nessus`.
- **Metasploitable tidak merespons**: `docker compose logs metasploitable2`. Servis dinyalakan oleh `/bin/services.sh`, beri waktu ±30 detik setelah start.

## Struktur

```
vuln-scan-lab/
├── docker-compose.yml
├── .env.example
├── Makefile
├── scripts/lab.sh
├── recon/
│   ├── Dockerfile      # recon box (Kali)
│   ├── recon.sh        # skrip recon bertahap
│   └── output/         # hasil recon (di-ignore git)
└── README.md
```
