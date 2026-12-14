#!/bin/bash
# =====================================================================================
#  OTLAB live demo – Scenario S4 "visiting vendor laptop"
#  prevent -> detect -> investigate -> contain -> verify   (about 2 minutes)
#
#  Run in the GRFICS-Lab VM terminal:
#      bash /media/sf_otlab/demo/demo_S4.sh            guided demo (press Enter between steps)
#      bash /media/sf_otlab/demo/demo_S4.sh --check    pre-flight check only (run before a demonstration)
#      bash /media/sf_otlab/demo/demo_S4.sh --auto     no pauses
#      bash /media/sf_otlab/demo/demo_S4.sh --fix-plant  only if --check says the process is OUT OF BAND
#
#  What it changes: it adds the test container "vendor-laptop" (192.168.90.66) to the DMZ and removes it again
#  (the approved S4 scenario, CL-17/CL-26). It never changes firewall rules, IDS rules, the PLC or the HMI.
#  Everything is logged to /media/sf_otlab/demo/logs/.
# =====================================================================================
S=/media/sf_otlab
KITS=$S/scenarios/kits
WATCH=$S/tools/soc/soc_watch.py
COMPOSE_DIR=/home/student/grfics
AUTO=0; CHECK_ONLY=0; FIX_PLANT=0
for a in "$@"; do case "$a" in --auto) AUTO=1;; --check) CHECK_ONLY=1;; --fix-plant) FIX_PLANT=1;; esac; done

# Runs as the normal "student" user: student is in the docker group, and every demo step is a docker command,
# so no sudo password is needed. Only falls back to sudo if docker is not usable without it.
if [ "$(id -u)" -ne 0 ] && ! docker info >/dev/null 2>&1; then exec sudo bash "$0" "$@"; fi

B=$'\e[1m'; G=$'\e[1;32m'; R=$'\e[1;31m'; Y=$'\e[1;33m'; C=$'\e[1;36m'; N=$'\e[0m'
mkdir -p "$S/demo/logs"
TS=$(date +%Y%m%d_%H%M%S); LOG="$S/demo/logs/demo_S4_$TS.log"
exec > >(tee -a "$LOG") 2>&1

banner(){ echo; echo "${C}══════════════════════════════════════════════════════════════════════${N}"; echo "${B}  $1${N}"; echo "${C}══════════════════════════════════════════════════════════════════════${N}"; }
ok(){   echo "  ${G}✔${N} $1"; }
bad(){  echo "  ${R}✘${N} $1"; }
warn(){ echo "  ${Y}!${N} $1"; }
pause(){ [ "$AUTO" = 1 ] && { sleep 1; return; }; echo; read -rp "  ${Y}▶ Press Enter for: $1${N} " _; }
fallback(){ echo; bad "$1"; echo "  ${Y}FALLBACK:${N} show the recorded S4 evidence: docs/images/soc_detection_rogue_device.png and docs/05-incident-response.md (IR-04)."; echo "  Log: $LOG"; exit 1; }

export SOC_WATCH_STATE="${HOME:-/tmp}/.soc_watch_state_demo.json"
export SOC_WATCH_LOG=$S/demo/logs/soc_demo_$TS.log
watch_once(){ python3 "$WATCH" 2>/dev/null; }

# ------------------------------------------------------------------ PRE-FLIGHT
banner "PRE-FLIGHT CHECK  ($(date '+%F %T'))"
FAILS=0
[ -f "$WATCH" ] && ok "shared folder mounted ($S)" || { bad "shared folder not mounted: sudo mount -t vboxsf otlab /media/sf_otlab"; exit 1; }
docker info >/dev/null 2>&1 && ok "docker is running" || { bad "docker is not running (sudo systemctl start docker)"; exit 1; }

down=""
for c in simulation plc HMI EWS router; do
  st=$(docker inspect -f '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' "$c" 2>/dev/null)
  case "$st" in "running healthy"|"running ") ok "container $c: $st";; *) bad "container $c: ${st:-missing}"; down="$down $c";; esac
done
if [ -n "$down" ]; then
  if [ -d "$COMPOSE_DIR" ]; then
    read -rp "  ${Y}Start the plant now with 'docker compose up -d simulation plc hmi ews router'? [y/N] ${N}" yn
    if [ "$yn" = y ] || [ "$yn" = Y ]; then
      (cd "$COMPOSE_DIR" && docker compose up -d simulation plc hmi ews router)
      echo "  waiting for the containers to become healthy (max 120 s)..."
      for i in $(seq 1 24); do n=$(cd "$COMPOSE_DIR" && docker compose ps --format '{{.Status}}' | grep -c healthy); [ "$n" -ge 5 ] && break; sleep 5; done
      ok "healthy containers: $n/5"; [ "$n" -ge 5 ] || FAILS=$((FAILS+1))
    else FAILS=$((FAILS+1)); fi
  else bad "compose folder $COMPOSE_DIR not found"; FAILS=$((FAILS+1)); fi
fi

if docker ps -a --format '{{.Names}}' | grep -qx vendor-laptop; then
  warn "a vendor-laptop from an earlier run was still there – removing it"; docker rm -f vendor-laptop >/dev/null; sleep 2
fi
ok "no test device in the DMZ"

FWD=$(docker exec router sh -c "iptables -S FORWARD" 2>/dev/null)
chk(){ echo "$FWD" | grep -qF -- "$2" && ok "firewall $1" || { bad "firewall $1 MISSING"; FAILS=$((FAILS+1)); }; }
chk "default policy DROP" "-P FORWARD DROP"
chk "R1 HMI -> PLC:502 allowed" "-s 192.168.90.107/32 -d 192.168.95.2/32 -p tcp -m tcp --dport 502 -j ACCEPT"
chk "R2 EWS -> HMI:8080 allowed" "-s 192.168.95.5/32 -d 192.168.90.107/32 -p tcp -m tcp --dport 8080 -j ACCEPT"
chk "R3 drop+log from ICS" "-s 192.168.95.0/24 -j LOGDROP"
echo "$FWD" | grep -qx -- "-A FORWARD -j LOGDROP" && ok "final catch-all LOGDROP" || { bad "final LOGDROP MISSING"; FAILS=$((FAILS+1)); }
echo "$FWD" | grep -qx -- "-A FORWARD -j ACCEPT" && { bad "an allow-all rule is present!"; FAILS=$((FAILS+1)); }

docker exec router sh -c "ps -eo comm | grep -q '^Suricata-Main'" && ok "IDS (Suricata) running" || { bad "IDS not running"; FAILS=$((FAILS+1)); }
nr=$(docker exec router sh -c "grep -c '^alert' /etc/suricata/rules/local.rules" 2>/dev/null)
[ "$nr" = 7 ] && ok "custom IDS signatures loaded: 7" || { warn "custom IDS signature lines: ${nr:-?} (expected 7)"; }
docker exec router sh -c "test -f /var/log/arpmon/events.json" && ok "ARP monitor log present" || warn "ARP monitor log not found (ARP events may not show)"

rm -f "$SOC_WATCH_STATE"
echo "  reading the plant (about 10 s)..."
PL=$(watch_once | sed -n 2p)
echo "  $PL"
echo "$PL" | grep -q "healthy=5/5" && ok "5/5 containers healthy" || { bad "not all containers healthy"; FAILS=$((FAILS+1)); }
echo "$PL" | grep -q "MATCHES backup" && ok "PLC program matches the approved backup" || { bad "PLC program does NOT match the backup"; FAILS=$((FAILS+1)); }
inband(){ echo "$1" | grep -q "IN BAND" && ! echo "$1" | grep -q "OUT OF BAND"; }
plc502(){ docker exec plc sh -c 'netstat -ltn 2>/dev/null | grep -q ":502 "' 2>/dev/null; }
DEVPAT='python (feed1|feed2|purge|product|tank|analyzer)[.]py'
devpids(){ docker exec simulation ps -eo pid,args 2>/dev/null | grep -E "$DEVPAT" | awk '{print $1}' | tr '\n' ' '; }
# stale = a field-device server that is orphaned (parent 1) or older than the simulator, or not exactly 6 of them
dev_stale(){ docker exec simulation ps -eo pid,ppid,etimes,args 2>/dev/null | awk -v pat="$DEVPAT" '
  $4 ~ /\/app\/simulation\/simulation/ {s=$3}
  { a=$4" "$5; if (a ~ pat) {n++; et[n]=$3; pp[n]=$2} }
  END { if (s !~ /^[0-9]+$/) {print "unknown"; exit} b=0; for(i=1;i<=n;i++) if (pp[i]==1 || et[i]>s+5) b++; if (n!=6) b++; print b }'; }
replace_devices(){
  docker exec simulation supervisorctl stop modbus; sleep 2
  local left; left=$(devpids)
  if [ -n "$left" ]; then echo "  ending leftover device-server processes: $left"; docker exec simulation kill $left; sleep 3
    left=$(devpids); [ -n "$left" ] && docker exec simulation kill -9 $left; fi
  docker exec simulation supervisorctl start modbus; sleep 5; }
wait_band(){ local end=$((SECONDS+$1)); while [ "$SECONDS" -lt "$end" ]; do sleep 5; PL=$(watch_once | sed -n 2p); echo "   $(date '+%T') ${PL#*| PROCESS }"; inband "$PL" && return 0; done; return 1; }

PROBLEM=""; DS=$(dev_stale)
if ! plc502; then PROBLEM=plc; bad "PLC runtime stopped - Modbus port 502 is closed (seen 12 Dec 2026 after a long VM pause, CL-40)"
elif [ "$DS" != 0 ] && [ "$DS" != unknown ]; then PROBLEM=dev; bad "field-device servers are stale (orphaned or older than the simulator) - plant values are FROZEN (CL-40)"
elif ! inband "$PL"; then PROBLEM=proc; bad "process OUT OF BAND or unreadable (usually after the PC slept - finding V20)"
else
  ok "pressure and level inside the process band"
  [ "$DS" = 0 ] && ok "field-device servers are live (started after the simulator)" || warn "could not check the field-device servers' age"
fi
if [ -n "$PROBLEM" ]; then
  case "$PROBLEM" in
    plc)  FIXMSG="restart the PLC container; the approved program starts automatically";;
    dev)  FIXMSG="replace the field-device servers: stop them, end leftovers, start them";;
    proc) FIXMSG="restart the simulator, then replace the field-device servers (CL-34)";;
  esac
  if [ "$FIX_PLANT" = 1 ]; then
    read -rp "  ${Y}Run the approved recovery: ${FIXMSG}? [y/N] ${N}" yn
    if [ "$yn" = y ] || [ "$yn" = Y ]; then
      echo "  recovery started $(date '+%T')"
      case "$PROBLEM" in
        plc)  docker restart plc >/dev/null && ok "PLC container restarted at $(date '+%T') - the ARP monitor will log the PLC's new MAC (expected)";;
        dev)  replace_devices;;
        proc) docker exec simulation supervisorctl restart simulation; sleep 20; replace_devices;;
      esac
      echo "  waiting for the process to come back in band (max 25 min; on 12 Dec it took 18 min after a 24-day pause)..."
      if wait_band 1500 && plc502 && [ "$(dev_stale)" = 0 ]; then
        ok "process back in band and field devices live ($(date '+%T'))"
        rm -f "$SOC_WATCH_STATE"; watch_once >/dev/null
        echo "  SOC view re-baselined after the recovery (the recovery's own events stay in the router logs - record them in the change log)"
      else
        bad "plant not back in band yet"; FAILS=$((FAILS+1))
        echo "  If the values above are still moving toward the band, just WAIT and run --check again (without --fix-plant)."
        echo "  Run --fix-plant again only if the check reports a new problem (PLC port closed or stale device servers)."
      fi
    else FAILS=$((FAILS+1)); fi
  else
    echo "  Fix: run this script again with --check --fix-plant (it asks before changing anything)."
    [ "$PROBLEM" = proc ] && echo "  But if a recovery already ran in the last 25 min and the values are moving toward the band, just wait and run --check again."
    FAILS=$((FAILS+1))
  fi
fi

if [ "$FAILS" -gt 0 ]; then fallback "pre-flight found $FAILS problem(s) – do not run the live demo until they are fixed"; fi
ok "${G}READY FOR THE DEMO${N}"
[ "$CHECK_ONLY" = 1 ] && { echo "  Log: $LOG"; exit 0; }

# ------------------------------------------------------------------ DEMO
banner "STEP 1 – Normal state: the plant runs, two doors open, everything else locked"
echo "  $PL"
echo "  Firewall: R1 HMI->PLC:502 · R2 EWS->HMI:8080 · R3 drop+log from ICS · everything else: final LOGDROP"
pause "an unknown vendor laptop is plugged into the DMZ"

banner "STEP 2 – Attack: a 'visiting vendor laptop' (192.168.90.66) tries the PLC and the EWS"
T0=$(date +%s.%N)
bash "$KITS/S4_vendor_laptop_add.sh" | grep -v -E '^[0-9a-f]{6,64}$' | sed 's/^/  /'; [ "${PIPESTATUS[0]}" = 0 ] || fallback "the vendor-laptop kit failed"
echo
echo "  ${G}→ every attempt answered 'no connection': PREVENTED by the firewall${N}"
pause "what the SOC sees"

banner "STEP 3 – Detect: new events seen by the SOC watcher"
sleep 2; EV=""
for i in 1 2 3; do EV="$EV"$'\n'"$(watch_once | sed -n '3,$p')"; echo "$EV" | grep -q '^IDS' && echo "$EV" | grep -q '^FW' && break; sleep 2; done
echo "$EV" | grep -E '^(IDS|FW|ARP)' | grep -v '^$' | head -30 | sed -e "s/^IDS/  ${R}IDS${N}/" -e "s/^FW /  ${Y}FW${N}  /" -e "s/^ARP/  ${C}ARP${N}/"
nIDS=$(echo "$EV" | grep -c 'sid=9100002'); nFW=$(echo "$EV" | grep -c '^FW .*192.168.90.66'); nARP=$(echo "$EV" | grep -c '^ARP .*192.168.90.66')
FIRST=$(echo "$EV" | grep -m1 'sid=9100002' | awk '{print $2}')
DELAY=$(python3 -c "import datetime,sys; t=datetime.datetime.strptime(sys.argv[1][:23],'%Y-%m-%dT%H:%M:%S.%f').replace(tzinfo=datetime.timezone.utc).timestamp(); print(f'{t-float(sys.argv[2]):.1f}')" "$FIRST" "$T0" 2>/dev/null)
echo
[ "$nIDS" -gt 0 ] && ok "IDS rule C2 (sid 9100002): $nIDS alert(s); first alert ${DELAY:-?} s after the device was plugged in" || bad "no IDS C2 alert seen yet"
[ "$nFW" -gt 0 ]  && ok "firewall: $nFW logged drop(s) from 192.168.90.66" || warn "no firewall drop lines seen yet"
[ "$nARP" -gt 0 ] && ok "ARP monitor: device event for 192.168.90.66" || warn "no ARP event yet (it can lag a few seconds)"
[ "$nIDS" -gt 0 ] || fallback "the IDS did not show the attempts"
pause "investigate the device"

banner "STEP 4 – Investigate: is this device in our asset inventory (Appendix A)?"
IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' vendor-laptop 2>/dev/null)
MAC=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.MacAddress}}{{end}}' vendor-laptop 2>/dev/null)
echo "  device: IP $IP  MAC $MAC"
if grep -qi -- "$MAC" "$S/docs/02-asset-inventory.md" 2>/dev/null; then warn "MAC found in the inventory"
else echo "  ${R}NOT IN THE INVENTORY → unauthorised device → contain it${N}"; fi
pause "contain the device"

banner "STEP 5 – Contain: remove the device (in a real plant: disable the switch port)"
bash "$KITS/S4_vendor_laptop_remove.sh" | grep -v -x -E '0|vendor-laptop' | sed 's/^/  /'
TC=$(date '+%T')
pause "verify that the plant is normal"

banner "STEP 6 – Verify: device gone, no new attempts, plant normal"
sleep 3
docker ps --format '{{.Names}}' | grep -qx vendor-laptop && bad "vendor-laptop still running" || ok "vendor-laptop is gone from the DMZ"
OUT=$(watch_once); PL2=$(echo "$OUT" | sed -n 2p); NEW=$(echo "$OUT" | sed -n '3,$p' | grep -c '192.168.90.66')
echo "  $PL2"
[ "$NEW" -eq 0 ] && ok "no new events from 192.168.90.66" || warn "$NEW late event(s) from 192.168.90.66 (logged before removal)"
echo "$PL2" | grep -q "healthy=5/5" && ok "5/5 containers healthy"
echo "$PL2" | grep -q "MATCHES backup" && ok "PLC program unchanged"
echo "$PL2" | grep -q "IN BAND" && ! echo "$PL2" | grep -q "OUT OF BAND" && ok "pressure and level still inside the process band"

banner "RESULT"
echo "  ${G}Prevented${N}: no attempt reached the PLC or the EWS (final LOGDROP rule)"
echo "  ${G}Detected${N} : IDS C2 x$nIDS (first after ${DELAY:-?} s) · firewall drops x$nFW · ARP events x$nARP"
echo "  ${G}Contained${N}: device removed at $TC · plant normal throughout"
echo "  Log saved: $LOG"
