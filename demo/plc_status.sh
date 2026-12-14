#!/bin/bash
# OTLAB - read-only PLC runtime status (12 Dec 2026). Changes nothing.
# Run in the GRFICS-Lab VM as student:  bash /media/sf_otlab/demo/plc_status.sh
OUT="/media/sf_otlab/demo/logs/plc_status_$(date +%Y%m%d_%H%M%S).txt"
{
echo "== $(date '+%F %T %z')  (read-only)"
echo "== OpenPLC settings"
docker exec plc python3 -c "import sqlite3;c=sqlite3.connect('/workdir/webserver/openplc.db');[print(r) for r in c.execute('select * from Settings')]" 2>&1
echo "== active program"; docker exec plc cat /workdir/webserver/active_program 2>&1
echo "== PLC container start time / restart count"; docker inspect -f '{{.State.StartedAt}} restarts={{.RestartCount}} mac={{range .NetworkSettings.Networks}}{{.MacAddress}} {{end}}' plc 2>&1
echo "== start script"; docker exec plc cat /workdir/start_openplc.sh 2>&1 | head -30
echo "== runtime process"; docker exec plc sh -c 'ps -eo pid,stat,lstart,cmd | grep -v grep | grep -E "openplc|webserver"' 2>&1
} 2>&1 | tee "$OUT"
echo "saved: $OUT"
