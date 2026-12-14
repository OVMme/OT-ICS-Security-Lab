#!/bin/bash
# OTLAB - read-only status of the simulation container (12 Dec 2026). Changes nothing.
# Run in the GRFICS-Lab VM as student:  bash /media/sf_otlab/demo/sim_status.sh
OUT="/media/sf_otlab/demo/logs/sim_status_$(date +%Y%m%d_%H%M%S).txt"
{
echo "== $(date '+%F %T %z')  (read-only)"
echo "== supervisor programs"; docker exec simulation supervisorctl status 2>&1
echo "== all processes (pid ppid elapsed cpu cmd)"; docker exec simulation ps -eo pid,ppid,etime,time,cmd 2>&1 | cut -c1-150
echo "== listening TCP ports"; docker exec simulation sh -c 'netstat -ltnp 2>/dev/null || ss -ltnp 2>/dev/null' 2>&1 | head -30
echo "== supervisor config for modbus / simulation"; docker exec simulation sh -c 'grep -B1 -A8 -E "program:(modbus|simulation)" /etc/supervisor/conf.d/*.conf /etc/supervisord.conf 2>/dev/null' 2>&1 | head -40
echo "== modbus program log (last 15)"; docker exec simulation supervisorctl tail modbus 2>&1 | tail -15
echo "== simulation program log (last 15)"; docker exec simulation supervisorctl tail simulation 2>&1 | tail -15
} 2>&1 | tee "$OUT"
echo "saved: $OUT"
