#!/bin/bash
# OTLAB - read-only check after the 12 Dec PLC restart. Changes nothing.
# Run in the GRFICS-Lab VM as student:  bash /media/sf_otlab/demo/post_check.sh
OUT="/media/sf_otlab/demo/logs/post_check_$(date +%Y%m%d_%H%M%S).txt"
{
echo "== $(date '+%F %T %z')  (read-only)"
echo "== PLC container start / MAC"; docker inspect plc | grep -E '"StartedAt"|"MacAddress"|"RestartCount"'
echo "== PLC Modbus port"; docker exec plc sh -c 'netstat -ltn 2>/dev/null | grep ":502 "' 2>&1
echo "== router ARP neighbour for the PLC"; docker exec router ip neigh show 192.168.95.2 2>&1
echo "== ARP monitor: last 5 events"; docker exec router tail -n 5 /var/log/arpmon/events.json 2>&1 | cut -c1-220
echo "== Suricata: last 5 alerts (UTC)"; docker exec router sh -c 'grep "\"event_type\":\"alert\"" /var/log/suricata/eve.json | tail -n 5' 2>&1 | cut -c1-260
echo "== Firewall drops: last 3"; docker exec router tail -n 3 /var/log/ulog/netfilter_log.json 2>&1 | cut -c1-220
} 2>&1 | tee "$OUT"
echo "saved: $OUT"
