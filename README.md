# Security Lab: OWASP ZAP + DVWA + OWASP Juice Shop

Lab latihan web security lokal berbasis Docker. Semua port hanya di-bind ke `127.0.0.1`, dan target berada di network internal tanpa akses internet.

> Lab vulnerability scanning (Metasploitable2 + Greenbone/OpenVAS + Nessus) ada di folder terpisah: [`vuln-scan-lab/`](vuln-scan-lab/README.md).

> ⚠️ **Hanya untuk latihan lokal yang sah.** DVWA dan Juice Shop sengaja dibuat rentan. Jangan expose ke jaringan publik, dan jangan arahkan ZAP ke sistem yang bukan milik Anda atau tanpa izin tertulis.

## Isi

| Service | Image | URL di host |
|---|---|---|
| DVWA | `ghcr.io/digininja/dvwa` + MariaDB | http://127.0.0.1:8081 |
| OWASP Juice Shop | `bkimminich/juice-shop` | http://127.0.0.1:3000 |
| OWASP ZAP (UI via browser) | `ghcr.io/zaproxy/zaproxy:stable` | http://127.0.0.1:8080/zap/ |
| ZAP proxy | (sama) | `127.0.0.1:8090` |

## Prasyarat

- Docker Engine / Docker Desktop dengan Docker Compose v2
- RAM ±4 GB kosong (ZAP cukup berat)

## Setup

```bash
git clone <repo-ini> security-lab && cd security-lab
cp .env.example .env        # opsional: ubah port/password
./scripts/lab.sh up         # atau: make up
```

Cek status: `./scripts/lab.sh status`. Matikan: `./scripts/lab.sh down`. Reset total (hapus DB DVWA): `./scripts/lab.sh reset`.

## Kredensial default

| Aplikasi | Username | Password | Catatan |
|---|---|---|---|
| DVWA | `admin` | `password` | Pertama kali buka, klik **Create / Reset Database** di halaman `setup.php`, lalu login. Level keamanan diatur di *DVWA Security* (default dari `.env`: `low`). |
| Juice Shop | – | – | Daftar akun sendiri. Mencari kredensial admin adalah bagian dari tantangannya. Scoreboard juga harus "ditemukan". |
| ZAP | – | – | UI Webswing tanpa login (hanya di localhost). |

## Arsitektur jaringan

```
host (127.0.0.1 saja)
  ├─ :8081 ─► dvwa ──┐
  ├─ :3000 ─► juice-shop ──┤  lab-internal (internal: true, tanpa internet)
  └─ :8080/:8090 ─► zap ───┘      └─ dvwa-db
```

- `lab-internal`: network `internal: true`. Target, DB, dan ZAP saling terhubung di sini, tanpa jalur keluar ke internet.
- `lab-edge`: bridge biasa, hanya agar Docker bisa publish port ke `127.0.0.1`.
- `dvwa-db` hanya ada di `lab-internal` dan tidak di-publish ke host.

Dari dalam ZAP, target diakses dengan nama service:

- Juice Shop: `http://juice-shop:3000`
- DVWA: `http://dvwa`

## Menggunakan ZAP

### 1. Scan otomatis dari CLI (paling cepat)

```bash
./scripts/lab.sh baseline juice     # passive baseline scan Juice Shop
./scripts/lab.sh baseline dvwa      # passive baseline scan DVWA
./scripts/lab.sh fullscan juice     # spider + active scan (lebih lama, lebih agresif)
```

Laporan HTML + JSON tersimpan di `zap/reports/`. Skrip menjalankan container ZAP sementara di network `lab-internal`, jadi tidak mengganggu instance ZAP UI.

> Catatan DVWA: scan tanpa autentikasi hanya melihat halaman login. Untuk scan halaman di dalam DVWA, gunakan ZAP UI dengan context + login (lihat bawah).

### 2. ZAP UI di browser

1. Buka http://127.0.0.1:8080/zap/ (tunggu ±1 menit setelah `up`).
2. **Quick Start → Automated Scan**, isi URL `http://juice-shop:3000`, klik **Attack**.
3. Lihat hasil di tab **Alerts**. Export laporan: **Report → Generate Report**, simpan ke `/zap/wrk/` (muncul di `zap/reports/` di host).

### 3. ZAP sebagai proxy untuk browser Anda (manual testing)

1. Set proxy HTTP browser ke `127.0.0.1:8090` (disarankan pakai profil browser terpisah atau ekstensi seperti FoxyProxy).
2. Di browser, buka `http://juice-shop:3000` atau `http://dvwa` (nama service; di-resolve oleh ZAP di dalam network Docker).
3. Request akan muncul di tab **History** ZAP. Untuk HTTPS, impor root CA ZAP (**Tools → Options → Network → Server Certificates**), meski target lab ini HTTP.

### Scan DVWA dengan login (ZAP UI)

1. Proxy-kan browser ke ZAP, login ke `http://dvwa` (admin/password), set *Security Level* ke `low`.
2. Di ZAP, klik kanan `http://dvwa` di **Sites → Include in Context → New Context**.
3. **Context → Authentication**: pilih *Form-based*, tandai request POST `login.php` dari History sebagai login request.
4. Tambah user `admin/password`, set *Logged out indicator* misalnya `\Qlogin.php\E`.
5. Exclude `logout.php` dan `setup.php` dari context supaya scanner tidak logout/reset DB.
6. Jalankan **Spider** lalu **Active Scan** sebagai user tersebut.

## Kustomisasi

Ubah `.env` untuk port, password DB DVWA, level keamanan default DVWA, dan tag image. Untuk lab yang reproducible, pin tag image ke versi tertentu.

## Troubleshooting

- **Port sudah dipakai**: ganti port di `.env`, lalu `./scripts/lab.sh up` lagi.
- **DVWA "Could not connect to database"**: tunggu MariaDB siap beberapa detik, lalu refresh `setup.php`.
- **Laporan ZAP tidak tertulis (permission denied)**: `chmod 777 zap/reports` (skrip sudah melakukannya).
- **ZAP UI kosong/lambat**: cek `./scripts/lab.sh logs zap`; ZAP butuh memori cukup.

## Struktur

```
.
├── docker-compose.yml
├── .env.example
├── Makefile
├── scripts/lab.sh
├── zap/reports/        # output laporan ZAP (di-ignore git)
└── vuln-scan-lab/      # lab terpisah: Metasploitable2 + Greenbone + Nessus
```
