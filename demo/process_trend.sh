#!/bin/bash
# OTLAB - read-only process trend (12 Dec 2026). Changes nothing on the plant (only copies a read helper to /tmp in the HMI container, as soc_watch.py does).
# Reads PLC input registers IR100-IR109 (FC4) from the HMI 6 times, 3 s apart, to see whether the values move.
# Run in the GRFICS-Lab VM as student:  bash /media/sf_otlab/demo/process_trend.sh
OUT="/media/sf_otlab/demo/logs/process_trend_$(date +%Y%m%d_%H%M%S).txt"
cat > /tmp/ir_read.sh <<'EOF'
exec 3<>/dev/tcp/192.168.95.2/502 2>/dev/null || { echo ERR; exit 0; }
printf '\x00\x32\x00\x00\x00\x06\x01\x04\x00\x64\x00\x0a' >&3
R=$(timeout 2 head -c 29 <&3 | od -An -tu1 | tr -s ' ' | sed 's/^ //'); exec 3<&- 3>&-
set -- $R; [ "$8" = "4" ] || { echo ERR; exit 0; }
shift 9; o=""; while [ $# -ge 2 ]; do o="$o $(( $1*256 + $2 ))"; shift 2; done; echo "$o"
EOF
docker cp /tmp/ir_read.sh HMI:/tmp/ir_read.sh >/dev/null
{
echo "== $(date '+%F %T %z')  IR100..IR109 raw (read-only)"
for i in 1 2 3 4 5 6; do echo "$(date '+%T') $(docker exec HMI bash /tmp/ir_read.sh)"; sleep 3; done
echo "== simulation process CPU time (should grow if it runs)"
docker exec simulation sh -c 'ps -eo pid,etime,time,cmd | grep -v grep | grep -iE "simulation|python" | head -5'
sleep 5
docker exec simulation sh -c 'ps -eo pid,etime,time,cmd | grep -v grep | grep -iE "simulation|python" | head -5'
} 2>&1 | tee "$OUT"
echo "saved: $OUT"
