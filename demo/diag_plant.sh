#!/bin/bash
# OTLAB - read-only plant diagnosis (12 Dec 2026). Changes nothing: only ps / ss / logs / tcpdump / iptables -L.
# Run in the GRFICS-Lab VM as student:  bash /media/sf_otlab/demo/diag_plant.sh
S=/media/sf_otlab
OUT="$S/demo/logs/diag_plant_$(date +%Y%m%d_%H%M%S).txt"
{
echo "== $(date '+%F %T %z')  (read-only diagnosis)"
echo "== simulation programs"; docker exec simulation supervisorctl status 2>&1
echo "== PLC processes"; docker exec plc sh -c 'ps aux 2>/dev/null | grep -v grep | grep -iE "openplc|core|webserver|python"' 2>&1 | cut -c1-160
echo "== PLC listening ports"; docker exec plc sh -c 'ss -ltn 2>/dev/null || netstat -ltn 2>/dev/null || cat /proc/net/tcp | head -20' 2>&1 | head -20
echo "== PLC log (last 20)"; docker logs --tail 20 plc 2>&1 | cut -c1-180
echo "== HMI -> PLC:502 TCP connect"; docker exec HMI bash -c 'timeout 3 bash -c "</dev/tcp/192.168.95.2/502" && echo CONNECT_OK || echo CONNECT_FAIL' 2>&1
echo "== HMI -> PLC:502 Modbus read"; docker exec HMI bash /tmp/hmi_read_pl.sh 2>&1
echo "== PLC -> field devices TCP connect (502)"; for ip in 192.168.95.10 192.168.95.11 192.168.95.12 192.168.95.13 192.168.95.14 192.168.95.15; do docker exec plc bash -c "timeout 2 bash -c '</dev/tcp/$ip/502' && echo '$ip OK' || echo '$ip FAIL'" 2>&1; done
echo "== Modbus packets seen by router (6 s, any interface)"; docker exec router timeout 6 tcpdump -nn -i any -c 15 'tcp port 502' 2>&1 | tail -17
echo "== router FORWARD chain counters"; docker exec router iptables -L FORWARD -v -n 2>&1 | head -14
echo "== router neighbours"; docker exec router ip neigh 2>&1 | head -12
echo "== HMI log (last 10)"; docker logs --tail 10 HMI 2>&1 | cut -c1-180
echo "== done $(date '+%T')"
} 2>&1 | tee "$OUT"
echo "saved: $OUT"
