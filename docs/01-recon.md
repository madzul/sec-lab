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

Pemisahan ini disengaja: recon aktif hanya mungkin ke target dalam scope, dan sumber publik tidak bisa tercampur dengan trafik ke lab. Isi tool kedua container sama (nmap, dnsutils, whois, curl, whatweb, nikto, gobuster, dirb, smbclient, enum4linux, snmp, tcpdump). Hasil kerja tersimpan di `recon/work/` di host.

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

## Latihan

Catat setiap perintah, waktu, dan hasilnya. Simpan output ke `/work` (mis. `nmap ... -oA /work/<nama>`).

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

## Catatan

- Hasil `nmap -O` dan sebagian banner terhadap Metasploitable2 di Docker berbeda dari VM asli, karena container memakai kernel host. Diskusikan perbedaan ini sebagai keterbatasan lab.
- Scan cepat dengan timing agresif tetap bisa membebani laptop; mulai dari opsi default.
- Jangan ubah network container `recon` atau `osint`. Pemisahan lab dan internet adalah bagian dari RoE.
