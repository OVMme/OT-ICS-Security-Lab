#!/bin/bash
# ACTOR scheduler for the blind team test on ONE shared computer (Incident and Compliance Lead runs it; nobody watches the screen).
# Picks hidden random start times for S1 and S4 inside the window, so the observer (SOC Analyst) cannot know
# when anything happens - not even the actor knows the exact minute. Times are written only to the sealed folder.
#   sudo ACTOR="Incident and Compliance Lead" bash /media/sf_otlab/scenarios/blind-test/blind_schedule.sh [window_minutes, default 40]
# Uses transient systemd timers (systemd-run): nothing permanent is installed; they disappear after running or on reboot.
set -e
[ -n "${ACTOR:-}" ] || { echo "Start with: sudo ACTOR=\"Your Name\" bash $0"; exit 1; }
W=${1:-40}; [ "$W" -ge 30 ] || { echo "window must be at least 30 minutes"; exit 1; }; B=/media/sf_otlab/scenarios/blind-test; D=$B/actor_sealed; mkdir -p "$D"
S1=$(( (RANDOM % (W*60/2 - 300)) + 300 ))                 # S1 between 5 min and half the window
S4=$(( S1 + 600 + (RANDOM % (W*60 - S1 - 900)) ))          # S4 at least 10 min after S1, 5 min before the end
TAG=$(date +%H%M%S)
systemd-run --quiet --unit=blind-s1-$TAG --on-active=${S1}s --setenv=ACTOR="$ACTOR" /bin/bash $B/blind_S1_actor.sh
systemd-run --quiet --unit=blind-s4-$TAG --on-active=${S4}s --setenv=ACTOR="$ACTOR" /bin/bash $B/blind_S4_actor.sh
{ echo "scheduled by: $ACTOR at $(date '+%F %T %z'); window ${W} min"
  echo "S1 planned start: $(date -d "+${S1} sec" '+%F %T %z')"
  echo "S4 planned start: $(date -d "+${S4} sec" '+%F %T %z')"; } > "$D/schedule_$TAG.txt"
clear; echo "Two scenarios are scheduled at hidden times within the next $W minutes."
echo "Close this terminal. Do not tell the observer anything. The times are sealed in actor_sealed/ for the debrief."
