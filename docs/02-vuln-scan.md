# Tahap 2 — Vulnerability Scanning (P5: Lab 1)

Tujuan: memindai Metasploitable2 dengan dua scanner (Greenbone/OpenVAS dan Nessus Essentials), memvalidasi temuan, dan membandingkan hasilnya.

Jalankan scanner **bergantian** (masing-masing butuh ±4 GB RAM):

```bash
./lab up greenbone     # Metasploitable2 + Greenbone
./lab down
./lab up nessus        # Metasploitable2 + Nessus
```

Target scan: **Metasploitable2 `172.30.10.10` saja** (`./lab targets`).

## Greenbone / OpenVAS

1. `./lab up greenbone`, lalu tunggu. Feed (NVT, SCAP, CERT) datang sebagai image resmi; setelah image terunduh, gvmd masih perlu memuat feed ke database, dan ini bisa lama. Pantau: `./lab logs gvmd`.
2. Buka http://127.0.0.1:9392, login `admin` / `admin`, lalu ganti password: `./lab gb-password`.
3. **Administration → Feed Status**: tunggu semua feed *Current* sebelum scan. Kalau belum, hasil bisa kosong atau muncul error "Failed to find config".
4. **Configuration → Port Lists**: pakai *All IANA assigned TCP* (atau *All TCP and Nmap top 100 UDP*).
5. **Configuration → Targets → New Target**: Hosts `172.30.10.10`, port list di atas, *Alive Test* `Consider Alive` (ICMP di container kadang tidak dibalas).
6. **Scans → Tasks → New Task**: scanner *OpenVAS Default*, scan config *Full and fast*. Untuk laptop terbatas, turunkan concurrency di task (maks. NVT per host dan host paralel).
7. Hasil di **Scans → Reports**; export PDF/XML dari ikon unduh.

Opsional: scan terautentikasi (SSH) dengan kredensial `msfadmin` / `msfadmin` di **Configuration → Credentials** untuk hasil *Local Security Checks*.

## Nessus Essentials

1. Isi `NESSUS_ACTIVATION_CODE` dan `NESSUS_PASSWORD` di `.env` (kode gratis dari tenable.com), lalu `./lab up nessus`.
2. Buka https://127.0.0.1:8834 (sertifikat self-signed). Tunggu *Initializing / Downloading plugins* selesai, bisa 15–60 menit (`./lab logs nessus`).
3. **New Scan → Basic Network Scan**, Targets `172.30.10.10`. Opsional: tab **Credentials → SSH** `msfadmin` / `msfadmin`.
4. **Launch**, lalu lihat tab *Vulnerabilities*.

Batasan Nessus Essentials yang perlu diingat:

- Lisensi Essentials dibatasi **5 IP**. Cukup untuk lab ini (satu target).
- Essentials **tidak menyediakan fitur report dan export**. Laporan Lab 1 untuk Nessus disusun **manual**: screenshot hasil dan tabel temuan berisi plugin ID, nama, host/port, dan severity.
- Container Nessus tersambung ke internet (aktivasi dan plugin). Dari UI Nessus Anda tetap **hanya** boleh memasukkan target lab.
- Aktivasi tersimpan di container. `./lab down` lalu `up` membuat container baru dan Nessus mengaktivasi ulang; bila kode ditolak, reset kode di akun Tenable. Untuk jeda sementara: `docker stop seclab-nessus` dan `docker start seclab-nessus`.

## Membandingkan hasil

Metasploitable2 cocok untuk membandingkan scanner. Catat temuan yang muncul di Greenbone saja, Nessus saja, atau keduanya, beserta kemungkinan penyebabnya (cakupan plugin/feed, kredensial, konfigurasi scan). Bandingkan CVE dan skor CVSS beserta vektornya, bukan label severity masing-masing vendor, karena skala dan versi CVSS keduanya bisa berbeda.

Keterbatasan lab Docker: Metasploitable2 di sini adalah image komunitas yang berjalan dengan kernel host. Temuan level OS (deteksi OS, kernel, EoL) dan sebagian layanan bisa berbeda dari VM Metasploitable 2 asli. Catat ini di bagian keterbatasan laporan.

## Troubleshooting

- **Subnet bentrok** (`Pool overlaps with other one`): ganti `LAB_SUBNET` dan semua IP di `.env`.
- **Port 9392/9443/8834 terpakai**: ganti port di `.env`.
- **GSA "Greenbone Vulnerability Manager service is not responding"**: gvmd masih memuat feed; tunggu, cek `./lab logs gvmd`.
- **Scan Greenbone selesai dengan 0 hasil**: *Alive Test* `Consider Alive` dan feed sudah *Current*.
- **Nessus macet di Initializing**: cek koneksi internet host, lalu `./lab logs nessus`.
- **Metasploitable2 tidak merespons**: `./lab logs metasploitable2`; layanan dinyalakan `/bin/services.sh`, beri waktu ±30 detik.
- **Mengikuti rilis feed Greenbone terbaru**: `FEED_RELEASE` di `compose/greenbone.yml` mengikuti compose resmi Greenbone (saat ini `24.10`).
