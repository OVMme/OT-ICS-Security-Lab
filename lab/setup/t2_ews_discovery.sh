#!/usr/bin/env bash
# OTLAB asset discovery (T2) - runs INSIDE the EWS (192.168.95.5). Low-impact by design:
#  1) host discovery only (ARP on local ICS segment, ICMP/TCP-ping across the router to DMZ), no port probes
#  2) port discovery ONE host at a time, TCP connect scan, hand-picked IT+ICS port list,
#     max 10 packets/s, no parallelism, 5 s pause between hosts; version detection kept light; PLC gets NO -sV.
set -uo pipefail
OUT=/tmp/t2; mkdir -p $OUT
echo "== $(date -Is) on $(hostname) $(hostname -I) =="
echo "== 2.2 host discovery =="
for NET in 192.168.95.0/24 192.168.90.0/24; do
  tag=${NET%%.0/24}
  nmap -sn --max-rate 20 "$NET" -oN $OUT/sweep_${tag}.txt -oG $OUT/sweep_${tag}.gnmap
done
grep -h "Status: Up" $OUT/sweep_*.gnmap | awk '{print $2, $3}' | sort -t. -k3,3n -k4,4n -u | tee $OUT/live_hosts.txt
echo "== 2.3 port discovery (one host at a time) =="
PORTS="T:21,22,23,25,53,80,102,135,139,443,445,502,1883,2222,2404,3306,3389,4840,5000,5432,5601,5900,5901,6080,6081,8000,8080,8443,8888,9000,20000,44818,47808,55555"
for H in $(awk '{print $1}' $OUT/live_hosts.txt); do
  [ "$H" = "$(hostname -I | tr ' ' '\n' | grep 192.168.95)" ] && { echo "skip self $H"; continue; }
  if [ "$H" = "192.168.95.2" ]; then SV=""; else SV="-sV --version-intensity 2"; fi
  echo "--- $H ($(date +%T)) ---"
  nmap -sT -Pn -p "$PORTS" --max-rate 10 --max-parallelism 1 $SV "$H" -oN $OUT/ports_$H.txt | grep -E "^[0-9]+/|Nmap scan report|MAC|Service Info"
  sleep 5
done
echo "== self (EWS) listening sockets =="; (ss -lntu 2>/dev/null || netstat -lntu 2>/dev/null || cat /proc/net/tcp | head -20)
echo "== done $(date -Is) =="
