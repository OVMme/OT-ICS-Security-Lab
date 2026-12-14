#!/bin/bash
# CL-10 verification WITHOUT reading or recording any password.
#   sudo bash /media/sf_otlab/tools/cl10_verify.sh snapshot   # before the team changes passwords
#   sudo bash /media/sf_otlab/tools/cl10_verify.sh check      # after: prints CHANGED / UNCHANGED per account
#   sudo bash /media/sf_otlab/tools/cl10_verify.sh clean      # delete the root-only fingerprints when done
# How: for each account the stored credential field (hash, or plaintext for OpenPLC) is fed straight into an
# HMAC with a random key kept in /root/.cl10 (mode 700). Only the HMAC is kept, never printed, and is useless
# without that key. Output is limited to CHANGED/UNCHANGED + time.
set -u; D=/root/.cl10; umask 077; mkdir -p $D
[ -f $D/key ] || head -c 32 /dev/urandom > $D/key
fp(){ python3 -c 'import sys,hmac,hashlib;k=open("/root/.cl10/key","rb").read();print(hmac.new(k,sys.stdin.buffer.read(),hashlib.sha256).hexdigest())'; }
field(){ case $1 in
  plc_openplc)  docker exec plc python3 -c "import sqlite3;c=sqlite3.connect('/workdir/webserver/openplc.db');r=c.execute(\"select password from Users where username='openplc'\").fetchone();print(r[0] if r else '')" ;;
  fwui_admin)   docker exec router python3 -c "import json;u=[x for x in json.load(open('/etc/firewall/config.json'))['users'] if x['username']=='admin'];print(u[0]['password_hash'] if u else '')" ;;
  hmi_admin)    docker exec HMI mysql -uroot -N -e "select password from scadalts.users where username='admin'" ;;
  ews_engineer) docker exec EWS getent shadow engineer | cut -d: -f2 ;;
  vm_student)   getent shadow student | cut -d: -f2 ;;
  esac; }
ACC="plc_openplc fwui_admin hmi_admin ews_engineer vm_student"
case ${1:-} in
  snapshot) for a in $ACC; do v=$(field $a | fp); echo "$a $v" ; done > $D/before; echo "fingerprints saved $(date '+%F %T %z') (nothing printed)";;
  check) [ -f $D/before ] || { echo "no snapshot - run 'snapshot' first"; exit 1; }
         echo "CL-10 check $(date '+%F %T %z')"
         for a in $ACC; do b=$(awk -v a=$a '$1==a{print $2}' $D/before); n=$(field $a | fp); [ -z "$(field $a)" ] && r="NOT FOUND" || { [ "$b" = "$n" ] && r=UNCHANGED || r=CHANGED; }; printf '  %-13s %s\n' $a "$r"; done
         docker exec EWS sh -c "ps -eo args | grep -q '[x]11vnc.*-rfbauth'" && echo "  ews_vnc       PASSWORD SET (-rfbauth)" || echo "  ews_vnc       NO PASSWORD (x11vnc without -rfbauth)";;
  clean) rm -rf $D && echo "fingerprints deleted";;
  *) echo "usage: $0 snapshot|check|clean";;
esac
