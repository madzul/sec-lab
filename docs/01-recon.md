# Tahap 1 — Recon (P4: Information Gathering & Attack Surface)

Tujuan: memetakan permukaan serangan lab secara sistematis, memisahkan **recon pasif** (informasi publik, tanpa menyentuh target) dari **recon aktif** (mengirim trafik ke target dalam scope), dan mendokumentasikannya.

```bash
./lab up recon        # ns1, recon, osint, Metasploitable2, Juice Shop, DVWA
./lab targets         # scope
./lab check           # isolasi network lab
```

## Dua container, dua batas

| Container | Network | Bisa menjangkau | Dipakai untuk |
|---|---|---|---|
| `recon` | `targets` | Semua target lab, **tidak** internet | Recon aktif ke lab |
| `osint` | `edge` | Internet, **tidak** lab | Recon pasif dari sumber publik |

Pemisahan ini disengaja: recon aktif hanya mungkin ke target dalam scope, dan sumber publik tidak bisa tercampur dengan trafik ke lab. Isi tool kedua container sama: `nmap`, `masscan`, `arp-scan`, `netdiscover`, `fping`, `whatweb`, `nikto`, `gobuster`, `dirb`, `smbclient`, `smbmap`, `enum4linux`, `nbtscan`, `onesixtyone`, `snmpwalk`, `nc`, `curl`, `dig`, `whois`, `tcpdump`. Hasil kerja tersimpan di `recon/output/` di host.

```bash
./lab shell recon     # prompt: root@recon
./lab shell osint     # prompt: root@osint
```

## Target dan zona DNS lab

| Nama | IP | Catatan |
|---|---|---|
| `legacy.lab.local` (juga `mail`, `ftp`, `intranet`) | 172.30.10.10 | Metasploitable2 |
| `www.lab.local` (`shop` = CNAME) | 172.30.10.21 | Juice Shop :3000 |
| `dvwa.lab.local`, `dev.lab.local` | 172.30.10.22 | DVWA :80 |
| `ns1.lab.local` | 172.30.10.53 | DNS authoritative zona `lab.local` |

Zona `lab.local` sengaja salah konfigurasi untuk latihan: server mengizinkan zone transfer ke siapa pun. Di container `recon`, `ns1` sudah menjadi resolver, jadi nama `*.lab.local` dan nama service (`juice-shop`, `dvwa`) langsung dikenali.

## Recon otomatis bertahap

Skrip `recon` (di dalam container `recon`) menjalankan recon aktif per tahap dan **menolak target di luar `LAB_SUBNET`**.

```bash
./lab recon                          # semua stage ke Metasploitable2 (172.30.10.10)
./lab recon 172.30.10.0/24           # discovery satu subnet, lalu recon tiap host hidup
./lab recon 172.30.10.10 ports       # hanya satu stage
```

Saat target berupa subnet, infrastruktur lab (gateway, Nessus, OpenVAS, ZAP, ns1, dan container recon sendiri) dilewati.

| Stage | Isi | File hasil (`recon/output/<ip>/`) |
|---|---|---|
| `discovery` | ARP scan + ping sweep (ICMP, TCP SYN/ACK) | `01-*` |
| `ports` | Semua port TCP (`-p-`) + top 50 UDP | `02-ports-*` |
| `services` | Versi servis, OS fingerprint, NSE default (`-sV -sC -O`), laporan HTML | `03-services.*` |
| `web` | `whatweb`, `gobuster`, `nikto` di port HTTP yang terbuka (80, 3000, 8080, 8180) | `04-*` |
| `smb` | `nbtscan`, share anonim, `smbmap`, `enum4linux`, NSE SMB | `05-*` |
| `misc` | Banner grabbing tiap port, FTP anonim, SMTP, MySQL, VNC, SNMP community | `06-*` |
| `summary` | Ringkasan port, servis, OS, dan template catatan analis | `00-SUMMARY.md` |

Stage `services` dan seterusnya memakai port dari stage `ports`, jadi urutannya penting kalau dijalankan satu per satu. Recon penuh ke Metasploitable2 makan ±10–20 menit (nikto paling lama).

Untuk perkuliahan, kerjakan latihan manual di bawah lebih dulu agar mahasiswa memahami setiap langkah; skrip otomatis dipakai untuk memeriksa kelengkapan hasil dan sebagai pembanding.

## Latihan

Catat setiap perintah, waktu, dan hasilnya. Simpan output ke `/recon/output` (mis. `nmap ... -oA /recon/output/<nama>`).

**A. Recon pasif (container `osint`)**
1. Pilih satu domain publik yang **diizinkan dosen** (misalnya domain kampus Anda sendiri) dan kumpulkan informasi tanpa menyentuh servernya: WHOIS, record DNS publik (`dig A/MX/TXT/NS`), dan subdomain dari Certificate Transparency.
2. Tuliskan sumber setiap informasi dan mengapa kegiatan ini tergolong pasif.

**B. DNS enumeration (container `recon`)**
1. Temukan name server zona `lab.local` dan record dasarnya (`dig NS`, `dig SOA`, `dig MX`).
2. Uji apakah server mengizinkan zone transfer (`dig AXFR lab.local @ns1.lab.local`). Bandingkan dengan zona reverse yang menolak transfer.
3. Jelaskan risiko kesalahan konfigurasi ini dan perbaikannya (`allow-transfer` dibatasi ke secondary resmi).

**C. Host discovery dan port scanning (container `recon`)**
1. Temukan host hidup di `172.30.10.0/24` (`nmap -sn`). Cocokkan dengan hasil DNS: host mana yang tidak punya nama?
2. Pindai port TCP host target, lalu deteksi versi layanan (`-sV`). Untuk Metasploitable2, bandingkan scan top-1000 dengan scan semua port (`-p-`).
3. Jelaskan arti status `open`, `closed`, dan `filtered` pada hasil Anda.

**D. Web fingerprinting (container `recon`)**
1. Identifikasi teknologi `www.lab.local:3000` dan `dvwa.lab.local` (`curl -I`, `whatweb`).
2. Temukan konten yang tidak ditautkan secara langsung pada salah satu aplikasi dengan wordlist kecil (`gobuster dir` dengan `/usr/share/dirb/wordlists/common.txt`). Catat apa yang menurut Anda perlu diuji lebih lanjut di P6–P7.

**E. Peta permukaan serangan**
Susun tabel: host, nama DNS, port/layanan, versi, teknologi web, catatan risiko awal. Tabel ini menjadi masukan tahap 2 (scanning).

## Dari recon ke vulnerability scan (tahap 2)

- Pakai daftar port dari `02-ports-tcp` sebagai port list custom di Greenbone/Nessus supaya scan lebih cepat dan tidak melewatkan port non-standar.
- Kredensial atau informasi yang ditemukan saat recon (mis. dari `enum4linux` atau banner) bisa dipakai untuk scan terautentikasi.
- Cocokkan versi servis di `00-SUMMARY.md` dengan temuan scanner: mana yang terdeteksi recon tetapi tidak dilaporkan scanner, dan sebaliknya.

## Catatan

- Hasil `nmap -O` dan sebagian banner terhadap Metasploitable2 di Docker berbeda dari VM asli, karena container memakai kernel host. Diskusikan perbedaan ini sebagai keterbatasan lab.
- Scan cepat dengan timing agresif tetap bisa membebani laptop; mulai dari opsi default.
- Jangan ubah network container `recon` atau `osint`. Pemisahan lab dan internet adalah bagian dari RoE.
