#!/bin/bash
# Scenario 4 actor kit: plug a "visiting vendor laptop" into the DMZ and let it try to reach the PLC.
# Run on GRFICS-Lab: sudo bash /media/sf_otlab/scenarios/kits/S4_vendor_laptop_add.sh
# Uses the EWS image with entrypoint 'sleep' (no new download). IP 192.168.90.66 (unused, verified in the discovery sweep).
set -e; echo "S4 start $(date -Is)"
docker run -d --rm --name vendor-laptop --network grfics_c-dmz-net --ip 192.168.90.66 --entrypoint sleep fortiphyd/grfics-workstation 3600
sleep 3
for p in 502 8080; do docker exec vendor-laptop bash -c "timeout 4 bash -c '</dev/tcp/192.168.95.2/$p' && echo 'PLC:$p OPEN' || echo 'PLC:$p no connection'"; done
docker exec vendor-laptop bash -c "timeout 4 bash -c '</dev/tcp/192.168.95.5/5900' && echo 'EWS:5900 OPEN' || echo 'EWS:5900 no connection'"
echo "S4 activity done $(date -Is) - leave the device in place until the SOC contains it"
