#!/bin/bash
# OBSERVER tool - save evidence BEFORE any containment (exercise rule). Read-only on the plant.
#   sudo bash /media/sf_otlab/scenarios/blind-test/preserve_evidence.sh <label e.g. INC1>
LBL=${1:-INC}; S=/media/sf_otlab; E=$S/evidence/blind-test/observer/evidence_${LBL}_$(date +%Y%m%d_%H%M%S); mkdir -p "$E"
echo "preserve start $(date '+%F %T %z') by ${OBSERVER:-UNSET}" | tee "$E/README.txt"
docker exec router sh -c 'tail -n 3000 /var/log/suricata/eve.json' | grep '"event_type":"alert"' > "$E/ids_alerts_tail.json"
docker exec router sh -c 'tail -n 500 /var/log/ulog/netfilter_log.json' > "$E/firewall_log_tail.json"
docker exec router sh -c 'tail -n 100 /var/log/arpmon/events.json' > "$E/arpmon_tail.json"
docker logs plc 2>&1 | grep -a 'POST /login' | tail -20 > "$E/plc_web_logins_tail.txt"
docker exec HMI sh -c "cat /usr/local/tomcat/logs/localhost_access_log.*.txt | grep -a 'POST /login.htm' | tail -20" > "$E/hmi_logins_tail.txt" 2>/dev/null
docker exec plc sh -c 'cat /workdir/webserver/active_program; sha256sum /workdir/webserver/st_files/$(cat /workdir/webserver/active_program)' > "$E/plc_program_state.txt"
docker ps --format '{{.Names}} {{.Status}} {{.Networks}}' > "$E/containers.txt"
docker network inspect grfics_c-dmz-net --format '{{range .Containers}}{{.Name}} {{.IPv4Address}} {{.MacAddress}}{{"\n"}}{{end}}' > "$E/dmz_members.txt"
docker exec router sh -c 'ls /tmp/blind_ring.pcap* 2>/dev/null' | while read f; do docker cp router:$f "$E/" ; done
U=student; ID=$(id -u $U); sudo -u $U env XDG_RUNTIME_DIR=/run/user/$ID WAYLAND_DISPLAY=wayland-0 DISPLAY=:0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$ID/bus gnome-screenshot -f /tmp/obs_$LBL.png 2>/dev/null && cp /tmp/obs_$LBL.png "$E/screen_at_preserve.png"
(cd "$E" && sha256sum * > SHA256SUMS)
echo "evidence saved in: $E" | tee -a "$E/README.txt"; ls "$E"
