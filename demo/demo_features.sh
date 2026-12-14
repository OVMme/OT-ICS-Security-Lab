#!/bin/bash
# OTLAB ICS Security - LIVE DEMONSTRATION: tour of the main security features of the
# GC Desalination Plant chemical-treatment lab (GRFICSv3), followed by the live attack demo.
#
#   Sections 1-7 are READ-ONLY: they only read configuration, logs and live process values.
#   Section 8 runs the approved live attack demo demo/demo_S4.sh, which adds and then removes the
#   test device vendor-laptop (192.168.90.66) in the DMZ - the same actions as scenario S4 (CL-17/CL-26/CL-39).
#
# Run in the GRFICS-Lab VM terminal as the normal user (no sudo, no password):
#   bash /media/sf_otlab/demo/demo_features.sh              guided tour (Enter between sections) + live attack
#   bash /media/sf_otlab/demo/demo_features.sh --no-attack  tour only (read-only)
#   bash /media/sf_otlab/demo/demo_features.sh --auto       no pauses (rehearsal)
S=/media/sf_otlab
AUTO=0; ATTACK=1
for a in "$@"; do case "$a" in --auto) AUTO=1;; --no-attack) ATTACK=0;; esac; done

[ -f "$S/tools/soc/soc_watch.py" ] || { echo "Shared folder not mounted. Run: sudo mount -t vboxsf -o dmode=777,fmode=777 otlab $S"; exit 1; }
docker info >/dev/null 2>&1 || { echo "Docker is not usable as $(whoami) - wait until the VM has fully started and try again."; exit 1; }

mkdir -p "$S/demo/logs"; TS=$(date +%Y%m%d_%H%M%S); LOG="$S/demo/logs/features_$TS.log"
exec > >(tee -a "$LOG") 2>&1

B=$'\e[1m'; G=$'\e[1;32m'; R=$'\e[1;31m'; Y=$'\e[1;33m'; C=$'\e[1;36m'; D=$'\e[2m'; N=$'\e[0m'
banner(){ echo; echo "${C}══════════════════════════════════════════════════════════════════════${N}"; echo "${B}  $1${N}"; echo "${C}══════════════════════════════════════════════════════════════════════${N}"; }
ok(){   echo "  ${G}✔${N} $1"; }
bad(){  echo "  ${R}✘${N} $1"; }
note(){ echo "  ${D}$1${N}"; }
pause(){ [ "$AUTO" = 1 ] && { sleep 1; return; }; echo; read -rp "  ${Y}▶ Press Enter for: $1${N} " _; }
rx(){ docker exec router sh -c "$1" 2>/dev/null; }
# Responsible role per part
A="Network Security Engineer"
M="SOC Analyst"
L="Incident and Compliance Lead"
presenter(){ echo "  ${Y}▸ Role:${N} ${B}$1${N}"; [ -n "$2" ] && echo "  ${Y}▸${N}            ${B}$2${N}"; echo; }

BASELINE_SHA=$(grep -oE 'BASELINE_PROGRAM_SHA = "[0-9a-f]{64}"' "$S/tools/soc/soc_watch.py" | grep -oE '[0-9a-f]{64}')
export SOC_WATCH_STATE="${HOME:-/tmp}/.soc_watch_state_features.json" SOC_WATCH_LOG="$S/demo/logs/soc_features_$TS.log"

banner "OTLAB – GC Desalination Plant, chemical treatment unit: security features ($(date '+%F %T'))"
echo "  Lab: GRFICSv3 (simulated plant, OpenPLC, Scada-LTS HMI, engineering workstation, firewall/IDS router)"
echo "  Sections 1–7 only READ the system. Section 8 is the live attack demo."
echo
echo "  ${B}Roles${N}"
printf "    %-58s → parts %s\n" "$A" "1, 2, 7" "$M" "3, 4, 6, 8" "$L" "5, 7, 8"
pause "1/8 the plant and its network zones – Network Security Engineer"

# ---------------------------------------------------------------- 1. ZONES
banner "1/8  The plant and its two network zones (DMZ / ICS)"
presenter "$A"
printf "  ${B}%-11s %-40s %-28s %s${N}\n" "Container" "Role" "Plant address(es)" "Health"
for c in HMI EWS plc simulation router; do
  case "$c" in
    HMI)        role="Operator HMI (Scada-LTS)";;
    EWS)        role="Engineering workstation";;
    plc)        role="PLC (OpenPLC) - process control";;
    simulation) role="Physical process + 6 field I/O devices";;
    router)     role="Zone boundary: firewall + IDS";;
  esac
  ips=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$c" 2>/dev/null | tr ' ' '\n' | grep '^192\.168\.' | sort | tr '\n' ' ')
  st=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$c" 2>/dev/null)
  [ "$c" = simulation ] && ips="$ips(+ devices .10–.15)"
  printf "  %-11s %-40s %-28s %s\n" "$c" "$role" "${ips:-?}" "${st:-missing}"
done
echo
echo "  DMZ  192.168.90.0/24 : HMI (supervisory, Purdue L3.5)"
echo "  ICS  192.168.95.0/24 : PLC, field devices, engineering workstation (Purdue L0–L2)"
echo "  The router is the ONLY path between the two zones. Inventory: 11 assets in Appendix A."
pause "2/8 the firewall"

# ---------------------------------------------------------------- 2. FIREWALL
banner "2/8  Firewall (least privilege): deny by default, only 2 allowed flows"
presenter "$A"
rx "iptables -L FORWARD -v -n -x" | awk '
NR==1 { if (match($0,/policy [A-Z]+/)) print "  Default policy: " substr($0,RSTART+7,RLENGTH-7) "  → anything not listed below is blocked"; print ""; next }
NR==2 { next }
{ p=$1; t=$3; s=$8; d=$9; x=""; for(i=10;i<=NF;i++) x=x" "$i
  if (t=="ACCEPT" && x ~ /RELATED/)                          l="Replies to sessions that were already allowed"
  else if (t=="DROP" && x ~ /INVALID/)                       l="Invalid packets: dropped"
  else if (t=="ACCEPT" && s=="192.168.90.107" && x ~ /dpt:502/)  l="R1  HMI -> PLC  Modbus/TCP 502 (the only Modbus client)"
  else if (t=="ACCEPT" && s=="192.168.95.5"  && x ~ /dpt:8080/) l="R2  EWS -> HMI  web 8080 (configure the HMI)"
  else if (t=="LOGDROP" && s=="192.168.95.0/24")             l="R3  anything else FROM the ICS zone: dropped + logged"
  else if (t=="ACCEPT" && s=="192.168.95.0/24")              l="(original GRFICS allow-all from ICS - never reached, R3 is above it)"
  else if (t=="LOGDROP")                                     l="Final rule: everything else dropped + logged"
  else                                                       l=t" "s" -> "d x
  printf "  %-70s %8s\n", l, p }'
note "Numbers = packets that matched each rule since the router last started (R1/R2 count new connections)"
nd=$(rx "grep -c 'FW DROP' /var/log/ulog/netfilter_log.json")
echo
ok "every blocked packet is logged: ${nd:-?} logged drops so far (router log /var/log/ulog)"
pause "3/8 the intrusion detection system – SOC Analyst"

# ---------------------------------------------------------------- 3. IDS
banner "3/8  Intrusion detection: Suricata with our own ICS signatures"
presenter "$M"
rx "ps -eo comm | grep -q '^Suricata-Main'" && ok "Suricata IDS running on the router (sees all DMZ ↔ ICS traffic)" || bad "Suricata is NOT running"
echo
printf "  ${B}%-9s %s${N}\n" "SID" "What our custom rule detects"
rx "grep '^alert' /etc/suricata/rules/local.rules" | sed -nE 's/.*msg:"OTLAB ([^"]*)".*sid:([0-9]+);.*/\2 \1/p' | sort -n | while read -r sid msg; do
  printf "  %-9s %s\n" "$sid" "${msg:0:86}"
done
echo
echo "  ${B}Alerts raised by these rules (router IDS log: tests, rehearsals, demos):${N}"
CNT=$(rx "grep -o '\"signature_id\":91000[0-9][0-9]' /var/log/suricata/eve.json" | sort | uniq -c)
for sid in 9100001 9100002 9100003 9100004 9100005 9100007 9100006; do
  n=$(echo "$CNT" | awk -v k="\"signature_id\":$sid" '$2==k{print $1}')
  printf "  %-9s %6s alert(s)\n" "$sid" "${n:-0}"
done
note "Rules v3 (CL-30): C1 non-HMI Modbus write · C2 DMZ host probing the ICS · C3 plant stop / manual takeover"
note "C4 internal set-point writes · C5/C5b HMI behaving unusually · C6 operator set-point writes"
pause "4/8 asset and ARP monitoring"

# ---------------------------------------------------------------- 4. ARP / ASSETS
banner "4/8  Asset monitoring: new or changed devices are reported (ARP monitor)"
presenter "$M"
na=$(rx "grep -v '\"ip\": \"172\\.18\\.' /var/log/arpmon/events.json | wc -l")
ok "ARP monitor (router, DMZ + ICS) – ${na:-?} device events recorded"
rx "grep -v '\"ip\": \"172\\.18\\.' /var/log/arpmon/events.json | grep -o '\"event\": \"[a-z_]*\"'" | sed 's/"event": //; s/"//g' | sort | uniq -c | while read -r n e; do
  printf "      %-14s %4s\n" "$e" "$n"
done
echo "  Latest events:"
rx "grep -v '\"ip\": \"172\\.18\\.' /var/log/arpmon/events.json | tail -n 3" | sed -E 's/.*"timestamp": "([^"]*)".*"event": "([^"]*)".*"ip": "([^"]*)".*"mac": "([^"]*)".*/      \1  \2  \3  mac \4/'
echo "  Each event is checked against the asset inventory (Appendix A, 11 known assets)."
note "A container restart gives it a new MAC, so restarts also appear here as changed_mac"
pause "5/8 PLC program integrity – Incident and Compliance Lead"

# ---------------------------------------------------------------- 5. PLC INTEGRITY
banner "5/8  PLC program integrity: the running program must match the approved backup"
presenter "$L"
act=$(docker exec plc cat /workdir/webserver/active_program 2>/dev/null | tr -d '[:space:]')
sha=$(docker exec plc sha256sum "/workdir/webserver/st_files/$act" 2>/dev/null | cut -c1-64)
echo "  Running program : ${act:-?}"
echo "  SHA-256 now     : ${sha:-?}"
echo "  Approved backup : ${BASELINE_SHA:-?}"
if [ -n "$sha" ] && [ "$sha" = "$BASELINE_SHA" ]; then ok "MATCHES – nobody has changed the PLC logic"
else bad "DOES NOT MATCH – unapproved PLC program change (incident IR-03 procedure)"; fi
note "Backup kept in evidence/plc-backup · in test S3 a change was caught in 33 s"
pause "6/8 live process monitoring – SOC Analyst"

# ---------------------------------------------------------------- 6. PROCESS (LIVE)
banner "6/8  Live process monitoring: reactor pressure and level inside the safe band"
presenter "$M"
docker exec HMI test -f /tmp/hmi_read_pl.sh 2>/dev/null || docker cp "$S/tools/soc/hmi_read_pl.sh" HMI:/tmp/hmi_read_pl.sh >/dev/null 2>&1
echo "  Band (±1 % of the normal baseline): pressure 2664.7–2731.4 kPa · level 43.4–44.6 %"
echo "  Three live readings from the PLC (same Modbus read the HMI makes):"
for i in 1 2 3; do
  set -- $(docker exec HMI bash /tmp/hmi_read_pl.sh 2>/dev/null)
  if [ "$#" = 2 ] && [ "$1" != ERR ]; then
    awk -v p="$1" -v l="$2" -v t="$(date +%T)" 'BEGIN{ pk=p*3200/65535; lv=l*100/65535; ib=(p>=54573&&p<=55939&&l>=28468&&l<=29213)?"IN BAND":"OUT OF BAND"; printf "    %s  pressure %7.1f kPa   level %5.1f %%   %s\n", t, pk, lv, ib }'
  else echo "    $(date +%T)  reading failed (PLC not answering)"; fi
  [ "$i" -lt 3 ] && sleep 3
done
PL=$(python3 "$S/tools/soc/soc_watch.py" 2>/dev/null | sed -n 2p)
echo
echo "  SOC watcher summary: ${PL:-not available}"
note "The SOC watcher (tools/soc/soc_watch.py) combines IDS, firewall, ARP, logins, PLC integrity and process in one view"
pause "7/8 access hardening and change control – Network Security Engineer / Incident and Compliance Lead"

# ---------------------------------------------------------------- 7. ACCESS + CHANGE CONTROL
banner "7/8  Access hardening and change control"
presenter "$A  (hardening)" "$L  (change control)"
ok "Default passwords replaced on all 5 accounts: PLC web, firewall UI, HMI, EWS engineer, VM user (CL-10, 18 Nov)"
ok "Old default password tested in S2 → rejected and flagged by the login watcher (IR-02)"
ok "Login watcher alerts on ≥3 failed logins within 5 minutes (CL-35)"
ncl=$(python3 -c "import csv;print(sum(1 for r in csv.reader(open('$S/docs/change-register.csv',encoding='utf-8')) if r and r[0].startswith('CL-')))" 2>/dev/null)
ok "Change log: ${ncl:-?} entries – each records the change, rationale, verified outcome and rollback"
echo "  Latest entries:"
python3 - "$S/docs/change-register.csv" <<'EOF' 2>/dev/null
import csv, sys
rows=[r for r in csv.reader(open(sys.argv[1],encoding='utf-8')) if r and r[0].startswith('CL-')]
for r in rows[-3:]:
    print(f"      {r[0]}  {r[1][:10]}  {r[2][:80]}")
EOF
note "Passwords are never written in any file, log or screenshot."

# ---------------------------------------------------------------- 8. LIVE ATTACK
if [ "$ATTACK" = 1 ]; then
  pause "8/8 LIVE ATTACK (scenario S4) – Incident and Compliance Lead + SOC Analyst"
  banner "8/8  Live attack and response: prevent → detect → investigate → contain → verify"
  presenter "$L  (runs the attack demo)" "$M  (explains the SOC view)"
  bash "$S/demo/demo_S4.sh" $( [ "$AUTO" = 1 ] && echo --auto )
  RC=$?
else
  RC=0; echo; note "Live attack skipped (--no-attack)."
fi

banner "END OF DEMONSTRATION"
echo "  Shown live: 2 zones · deny-by-default firewall · 7 custom IDS signatures · ARP/asset monitoring ·"
echo "  PLC integrity check · live process band · hardened access + change log$( [ "$ATTACK" = 1 ] && echo ' · live attack detected and contained')"
[ "$RC" = 0 ] || bad "the live attack part stopped early – use the recorded evidence (docs/05-incident-response.md, IR-04)"
echo "  Log of this run: $LOG"
