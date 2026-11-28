# Recon toolbox for KS-304 (P4). Base: official Kali Linux image.
FROM kalilinux/kali-rolling

ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      nmap ncat dnsutils whois curl ca-certificates \
      whatweb nikto gobuster dirb \
      smbclient enum4linux snmp \
      iputils-ping traceroute iproute2 netcat-openbsd tcpdump \
      jq less vim-tiny \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /work
CMD ["sleep", "infinity"]
