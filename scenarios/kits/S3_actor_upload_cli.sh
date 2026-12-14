#!/bin/bash
# Scenario 3 actor kit (run on GRFICS-Lab as root): CLI equivalent of the OpenPLC web "Upload program -> compile -> start".
# Uploads the comment-only edit S3_chemical_unapproved_edit.st (logic identical to 326339.st) under a new OpenPLC-style number,
# records it in the Programs table and makes it the active program - exactly what the web upload does - then starts it.
S=/media/sf_otlab; K=$S/scenarios/kits/S3_chemical_unapproved_edit.st; N=${1:-$(shuf -i 100000-999999 -n1).st}
echo "S3 start $(date -Is) new program file=$N"; sha256sum $K
docker cp $K plc:/workdir/webserver/st_files/$N
docker exec plc python3 -c "import sqlite3,time;c=sqlite3.connect('/workdir/webserver/openplc.db');c.execute('INSERT INTO Programs (Name, Description, File, Date_upload) VALUES (?,?,?,?)',('Chemical Reactor','','$N',int(time.time())));c.commit();print('Programs row added')"
docker exec plc sh -c "printf '%s\n' $N > /workdir/webserver/active_program"
docker exec plc pkill -f core/openplc; docker exec plc sh -c "cd /workdir/webserver && ./scripts/compile_program.sh $N 2>&1 | tail -2"
docker restart plc >/dev/null; echo "PLC restarted with $N $(date -Is)"
for i in $(seq 1 60); do v=$(docker exec HMI bash /tmp/hmi_read_pl.sh); [ "$v" != "ERR" ] && { echo "PLC answering again $(date -Is): $v"; break; }; sleep 2; done
echo "S3 actor done $(date -Is)"
