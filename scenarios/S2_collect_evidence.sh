#!/bin/bash
# S2 evidence collector - run right after the old-password attempt(s). Read-only. No passwords are logged
# anywhere: PLC, firewall-UI and HMI logs record only the URL and HTTP status of a login POST.
#   sudo bash /media/sf_otlab/scenarios/S2_collect_evidence.sh
S=/media/sf_otlab; E=$S/evidence/incidents/S2; mkdir -p "$E"
T=$(date +%Y%m%d_%H%M%S)
{
echo "S2 evidence collected $(date '+%F %T %z')"
echo "== SOC watcher (own state file, last 2 h of login events) =="
SOC_WATCH_STATE=/root/.soc_watch_state_s2.json SOC_WATCH_LOG=$E/S2_soc_console.log python3 $S/tools/soc/soc_watch.py
echo "== PLC web: POST /login (302 = success, 200 = rejected) =="; docker logs --since 2h plc 2>&1 | grep -a 'POST /login'
echo "== Firewall UI: POST /login =="; docker exec router sh -c "grep -a 'POST /login' /var/log/flask/flask-stderr.log | tail -10"
echo "== HMI Scada-LTS: POST /login.htm =="; docker exec HMI sh -c "cat /usr/local/tomcat/logs/localhost_access_log.*.txt | grep -a 'POST /login.htm' | tail -10"
echo "== Lockout check: OpenPLC/firewall UI have no attempt counter (code review); VM has no pam_faillock =="
} 2>&1 | tee "$E/S2_logs_$T.txt"
(cd "$E" && sha256sum * > SHA256SUMS)
