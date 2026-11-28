# Recon toolbox for KS-304 (P4). Base: official Kali Linux image.
# Built once (needs internet at build time). At runtime:
#   - the `recon` container is ONLY on the lab network (no internet),
#   - the `osint` container is ONLY on the internet (no lab).
FROM kalilinux/kali-rolling

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      nmap ncat masscan arp-scan netdiscover fping iputils-ping iproute2 traceroute \
      netcat-openbsd curl wget dnsutils whois tcpdump \
      whatweb nikto gobuster dirb \
      smbclient smbmap enum4linux nbtscan \
      snmp onesixtyone \
      ftp telnet openssh-client \
      python3 jq xsltproc less vim-tiny ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY recon.sh /usr/local/bin/recon
RUN chmod +x /usr/local/bin/recon

WORKDIR /recon/output
CMD ["sleep", "infinity"]
