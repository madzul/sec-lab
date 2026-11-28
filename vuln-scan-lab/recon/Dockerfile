# Recon / attacker box for the lab. Built once (needs internet at build time),
# then runs ONLY on the internal lab-targets network.
FROM kalilinux/kali-rolling

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      nmap masscan arp-scan netdiscover fping iputils-ping iproute2 \
      netcat-openbsd curl wget dnsutils whois \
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
