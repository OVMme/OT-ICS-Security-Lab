#!/bin/bash
# OBSERVER console (SOC Analyst) for the blind S1/S4 re-tests. Read-only on the plant.
#   sudo bash /media/sf_otlab/tools/soc/soc_monitor_loop.sh        (stop with Ctrl+C)
# - runs the SOC watcher continuously (a check about every 13 s) with its OWN state file (nobody else's checks can "use up" events)
# - starts a rolling packet capture on the router's DMZ interface (max 5 x 20 MB) so evidence exists
#   whenever the actor strikes; observer_end.sh stops it and keeps the files.
export SOC_WATCH_STATE=/root/.soc_watch_state_observer.json
export SOC_WATCH_LOG=/media/sf_otlab/evidence/blind-test/observer/observer_console.log
mkdir -p "$(dirname $SOC_WATCH_LOG)"
IF=$(docker exec router sh -c "ip -o -4 addr show | awk '/192.168.90.200/{print \$2}'")
# rolling capture: must be started DETACHED (docker exec -d), otherwise it dies when the exec session ends (found in rehearsal CL-29)
docker exec router sh -c "pgrep -f '[t]cpdump.*blind_ring' >/dev/null" || docker exec -d router tcpdump -nn -i $IF -C 20 -W 5 -w /tmp/blind_ring.pcap 'not port 43138'
sleep 2; docker exec router sh -c "pgrep -f '[t]cpdump.*blind_ring' >/dev/null" && echo "rolling capture RUNNING" || echo "WARNING: rolling capture NOT running"
echo "Observer console started $(date '+%F %T %z') - observer: ${OBSERVER:-UNSET (start with sudo OBSERVER=YourName bash ...)}. Ring capture on $IF."
echo "Each line = one check. New events are marked >>> (and the terminal beeps). Write the time YOU notice them on the observer log form."
while true; do
  out=$(python3 /media/sf_otlab/tools/soc/soc_watch.py)
  echo "$out" | sed -n 2p | sed "s/^/[$(date +%T)] /"
  n=$(echo "$out" | sed -n '3,$p'); if [ -n "$n" ]; then printf '\a'; echo "$n" | sed "s/^/   >>> /"; fi
  sleep 5      # one full check takes ~8 s (incl. a 5 s traffic sample), so a new check starts about every 13 s
done
