#!/bin/bash
# OTLAB - replace stale field-device Modbus servers in the simulation container (approved 12 Dec 2026, CL-40 step d).
# Touches ONLY the simulation container: stop the modbus program, end any leftover device-server processes,
# start the modbus program again, then read the process values to confirm they move.
# Run in the GRFICS-Lab VM as student:  bash /media/sf_otlab/demo/fix_device_servers.sh
OUT="/media/sf_otlab/demo/logs/fix_device_servers_$(date +%Y%m%d_%H%M%S).txt"
PAT='python (feed1|feed2|purge|product|tank|analyzer)\.py'
pids(){ docker exec simulation sh -c "ps -eo pid,args | grep -E '$PAT' | grep -v grep | awk '{print \$1}'" 2>/dev/null | tr '\n' ' '; }
{
echo "== $(date '+%F %T %z')  start"
echo "== device-server processes before: $(pids)"
echo "== $(date '+%T') supervisorctl stop modbus"; docker exec simulation supervisorctl stop modbus
sleep 2
LEFT=$(pids); echo "== leftover device-server processes after stop: ${LEFT:-none}"
if [ -n "$LEFT" ]; then
  echo "== $(date '+%T') ending leftovers (SIGTERM): $LEFT"; docker exec simulation kill $LEFT
  sleep 3; LEFT=$(pids)
  if [ -n "$LEFT" ]; then echo "== $(date '+%T') still running, SIGKILL: $LEFT"; docker exec simulation kill -9 $LEFT; sleep 1; fi
fi
echo "== device-server processes now: $(pids)"
echo "== :502 listeners now (should be none):"; docker exec simulation sh -c 'netstat -ltn 2>/dev/null | grep ":502 "' || echo "   none"
echo "== $(date '+%T') supervisorctl start modbus"; docker exec simulation supervisorctl start modbus
sleep 6
echo "== :502 listeners after start (PID should belong to the new run):"; docker exec simulation sh -c 'netstat -ltnp 2>/dev/null | grep ":502 "'
echo "== device-server processes after start: $(pids)"
echo "== process values IR100..IR109 raw, 8 samples 3 s apart (should change):"
cat > /tmp/ir_read.sh <<'EOF'
exec 3<>/dev/tcp/192.168.95.2/502 2>/dev/null || { echo ERR; exit 0; }
printf '\x00\x33\x00\x00\x00\x06\x01\x04\x00\x64\x00\x0a' >&3
R=$(timeout 2 head -c 29 <&3 | od -An -tu1 | tr -s ' ' | sed 's/^ //'); exec 3<&- 3>&-
set -- $R; [ "$8" = "4" ] || { echo ERR; exit 0; }
shift 9; o=""; while [ $# -ge 2 ]; do o="$o $(( $1*256 + $2 ))"; shift 2; done; echo "$o"
EOF
docker cp /tmp/ir_read.sh HMI:/tmp/ir_read.sh >/dev/null
for i in 1 2 3 4 5 6 7 8; do echo "$(date '+%T') $(docker exec HMI bash /tmp/ir_read.sh)"; sleep 3; done
echo "== $(date '+%F %T %z')  end"
} 2>&1 | tee "$OUT"
echo "saved: $OUT"
