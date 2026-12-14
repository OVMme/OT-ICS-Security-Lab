#!/bin/bash
# OBSERVER tool - end of the blind test window: stop the ring capture and keep it.
#   sudo bash /media/sf_otlab/scenarios/blind-test/observer_end.sh
S=/media/sf_otlab; E=$S/evidence/blind-test/observer/capture_$(date +%Y%m%d_%H%M%S); mkdir -p "$E"
docker exec router sh -c "pkill -f '[t]cpdump.*blind_ring'"; sleep 1
docker exec router sh -c 'ls /tmp/blind_ring.pcap* 2>/dev/null' | while read f; do docker cp router:$f "$E/"; done
(cd "$E" && sha256sum * > SHA256SUMS 2>/dev/null); echo "window closed $(date '+%F %T %z'); capture kept in $E"; ls -la "$E"
