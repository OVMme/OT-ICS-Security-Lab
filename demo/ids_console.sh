#!/bin/bash
# OTLAB - live IDS console (read-only): shows Suricata alerts from the router the moment they happen.
# Open it in a SECOND terminal before the live attack, so the alerts are visible the moment they appear.
#   bash /media/sf_otlab/demo/ids_console.sh          live alerts from now on (Ctrl+C to stop)
#   bash /media/sf_otlab/demo/ids_console.sh --last 10 show the last 10 alerts, then continue live
N=0; [ "$1" = "--last" ] && N="${2:-10}"
docker info >/dev/null 2>&1 || { echo "Docker is not usable - wait until the VM has fully started."; exit 1; }
echo -e "\e[1;36m══════════════ OTLAB IDS CONSOLE (Suricata on the router) – live alerts ══════════════\e[0m"
echo -e "\e[2mTime (local)   SID       Rule                                                     Source -> Destination:port\e[0m"
docker exec router sh -c "tail -n 2000 /var/log/suricata/eve.json | grep '\"event_type\":\"alert\"' | tail -n $N; tail -n 0 -F /var/log/suricata/eve.json" 2>/dev/null |
python3 -u -c '
import sys, json, datetime
for line in sys.stdin:
    try: j = json.loads(line)
    except Exception: continue
    if j.get("event_type") != "alert": continue
    a = j["alert"]
    if a.get("signature_id") == 2200074: continue          # checksum-offload artefact (same filter as soc_watch.py)
    try: t = datetime.datetime.fromisoformat(j["timestamp"].replace("+0000","+00:00")).astimezone().strftime("%H:%M:%S.%f")[:12]
    except Exception: t = j.get("timestamp","")[11:23]
    sev = a.get("severity", 3)
    col = "\033[1;31m" if sev == 1 else "\033[1;33m" if sev == 2 else "\033[0m"
    sig = a.get("signature","").replace("OTLAB ","")[:56]
    sid, src, dst, dp = a.get("signature_id"), j.get("src_ip"), j.get("dest_ip"), j.get("dest_port")
    print(f"{col}{t}  {sid}  {sig:<56} {src} -> {dst}:{dp}\033[0m", flush=True)
'
