# Tahap 3 — Web & API Security Testing (P6–P7: Lab 2)

Tujuan: menguji OWASP Juice Shop dan DVWA dengan ZAP mengikuti WSTG v4.2, memvalidasi alert menjadi finding, dan menyusun laporan.

```bash
./lab up web
```

| Aplikasi | Dari host (gateway) | Lewat ZAP (nama di network lab) | Kredensial |
|---|---|---|---|
| Juice Shop | http://127.0.0.1:3000 | `http://juice-shop:3000` | Daftar akun sendiri |
| DVWA | http://127.0.0.1:8081 | `http://dvwa` | `admin` / `password` |
| ZAP UI (Webswing) | http://127.0.0.1:8080/zap/ | — | tanpa login, hanya localhost |
| ZAP proxy | `127.0.0.1:8090` | — | — |

DVWA pertama kali: buka `setup.php`, klik **Create / Reset Database**, lalu login. Level awal diambil dari `DVWA_SECURITY_LEVEL` di `.env` (default `low`).

Juice Shop dan DVWA hanya berada di network lab tanpa internet. Host mengaksesnya lewat **gateway** (reverse proxy) atau **ZAP**; keduanya yang tersambung ke `edge`, bukan targetnya.

## Cara kerja yang disarankan: semua trafik lewat ZAP

1. Buka ZAP UI di http://127.0.0.1:8080/zap/ (tunggu ±1 menit setelah `up`). Set **mode Protected**.
2. Set proxy HTTP browser ke `127.0.0.1:8090` (pakai profil browser terpisah atau ekstensi seperti FoxyProxy).
3. Di browser, buka `http://juice-shop:3000` atau `http://dvwa`. Nama ini di-resolve oleh ZAP di dalam network lab.
4. Buat context, misalnya **JuiceShop** dengan regex `http://juice-shop:3000.*`, dan centang *In Scope*. Untuk DVWA: `http://dvwa.*`.
5. Jelajahi aplikasi (Manual Explore lewat browser tadi), lalu baca tab **History**, **Sites**, dan **Alerts**.

Laporan dari ZAP UI: **Report → Generate Report**, simpan ke `/zap/wrk/` (muncul di `zap/reports/` di host).

## DVWA dengan login (Lab 2)

1. Lewat browser yang diproksikan ke ZAP, login ke `http://dvwa` dan set *DVWA Security*.
2. Klik kanan `http://dvwa` di **Sites → Include in Context → New Context**.
3. **Context → Authentication**: *Form-based*, tandai request POST `login.php` dari History sebagai login request. Tambah user `admin/password`, *Logged out indicator* misalnya `\Qlogin.php\E`.
4. **Exclude** `logout.php` dan `setup.php` dari context agar scanner tidak logout atau mereset database.
5. Jalankan Spider lalu Active Scan sebagai user tersebut, sesuai pagar Active Scan di modul P7.

## Scan otomatis dari CLI

```bash
./lab baseline juice     # passive baseline scan Juice Shop
./lab baseline dvwa      # passive baseline (tanpa login: hanya halaman login)
./lab fullscan juice     # spider + active scan, lebih lama
```

Skrip menjalankan container ZAP sementara di network lab; laporan HTML dan JSON tersimpan di `zap/reports/`. Exit code 1/2 dari script ZAP berarti ditemukan alert FAIL/WARN, bukan error.

## Reset

- Juice Shop kembali bersih setiap container dibuat ulang (`./lab down` lalu `./lab up web`).
- `./lab reset` menghapus database DVWA. Setelah `up`, buka `setup.php` lagi.

## Troubleshooting

- **Port sudah dipakai**: ganti port di `.env`, lalu `./lab up web`.
- **DVWA "Could not connect to database"**: DVWA menunggu MariaDB sehat (healthcheck); bila masih muncul, tunggu beberapa detik lalu muat ulang `setup.php`.
- **Laporan ZAP tidak tertulis (permission denied)**: `chmod 777 zap/reports` (`./lab` sudah melakukannya).
- **ZAP UI kosong/lambat**: `./lab logs zap`; ZAP butuh memori cukup.
- **`http://juice-shop:3000` tidak terbuka di browser**: pastikan proxy browser mengarah ke `127.0.0.1:8090`. Tanpa ZAP, pakai `http://127.0.0.1:3000`.
