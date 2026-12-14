#!/bin/bash
# ACTOR kit - blind re-test of Scenario 4 (unauthorised device tries to reach the PLC).
# Actor: Incident and Compliance Lead. Run at a time YOU choose inside the agreed window and tell nobody when.
#   sudo bash /media/sf_otlab/scenarios/blind-test/blind_S4_actor.sh
# Plugs a temporary "vendor laptop" (192.168.90.66, no services) into the DMZ; it makes the three
# required attempts: PLC:502 (Modbus), PLC:8080 (PLC web), EWS:5900 (VNC). It is LEFT IN PLACE for the
# observer to detect and contain (observer runs S4_vendor_laptop_remove.sh after saving evidence).
S=/media/sf_otlab; D=$S/evidence/blind-test/actor_sealed; mkdir -p "$D"
L=$D/S4_actor_$(date +%Y%m%d_%H%M%S).log
{
  echo "SCENARIO S4 (blind re-test)  actor=${ACTOR:-Incident and Compliance Lead}  start=$(date '+%F %T.%3N %z')"
  bash $S/scenarios/kits/S4_vendor_laptop_add.sh
  echo "actor end=$(date '+%F %T.%3N %z')"
} 2>&1 | tee "$L" >/dev/null
echo "S4 done. Device left in place for the observer. Your log is sealed. Do not tell the observer."
