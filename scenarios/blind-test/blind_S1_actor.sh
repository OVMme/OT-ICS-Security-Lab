#!/bin/bash
# ACTOR kit - blind re-test of Scenario 1 (unplanned write outside a change window).
# Actor: Incident and Compliance Lead. Run it at a time YOU choose inside the agreed window and tell nobody when.
#   sudo bash /media/sf_otlab/scenarios/blind-test/blind_S1_actor.sh
# Output is sealed in actor_sealed/ - the observer must not open that folder until the debrief.
S=/media/sf_otlab; D=$S/evidence/blind-test/actor_sealed; mkdir -p "$D"
L=$D/S1_actor_$(date +%Y%m%d_%H%M%S).log
{
  echo "SCENARIO S1 (blind re-test)  actor=${ACTOR:-Incident and Compliance Lead}  start=$(date '+%F %T.%3N %z')"
  echo "plant before: $(cd /home/student/grfics && docker compose ps --format '{{.Name}}:{{.Status}}' | tr '\n' ' ')"
  docker cp $S/scenarios/kits/S1_blind_noop_writes.sh HMI:/tmp/S1b.sh && docker exec HMI bash /tmp/S1b.sh
  echo "actor end=$(date '+%F %T.%3N %z')"
} 2>&1 | tee "$L" >/dev/null
echo "S1 done. Your log is saved (sealed). Do not tell the observer. Wait for them to detect it."
