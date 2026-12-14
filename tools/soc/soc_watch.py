#!/usr/bin/env python3
"""OTLAB SOC watcher (read-only). Run on the GRFICS-Lab VM as root.
Collects NEW security events since the previous run and appends one timeline to
evidence/soc/soc_live.log (and prints it). Sources:
  IDS (Suricata eve.json alerts) | firewall drops (ulog) | ARP monitor (new device / MAC change)
  login attempts (PLC web, firewall UI, HMI) + failed-login bursts | PLC program integrity vs saved backup | plant health
  + process band check of reactor pressure/level (CL-35)
Nothing on the plant is changed: only `docker exec ... cat/grep/sha256sum`, a 5 s passive tcpdump and one
read-only Modbus FC4 read (2 input registers) from the HMI, the baseline Modbus client.
"""
import json, os, subprocess, datetime, sys

BASE = "/media/sf_otlab"
STATE = os.environ.get("SOC_WATCH_STATE", "/root/.soc_watch_state.json")   # separate state per observer (CL-21)
LOG = os.environ.get("SOC_WATCH_LOG", f"{BASE}/evidence/soc/soc_live.log")
BASELINE_PROGRAM_SHA = "6f740158220d900cdc6168274822f7816357625bcbaaa69e482c5f6d55cd90f5"  # 326339.st backup (baseline backup)
# CL-35 (finding V20): process band = +/-1 % of the baseline (raw FC4 IR108 pressure, IR109 level; 65535 = 3200 kPa / 100 %)
P_BAND, L_BAND = (54573, 55939), (28468, 29213)
FAIL_WINDOW_S, FAIL_THRESHOLD = 300, 3   # CL-35 (V15 lesson): alert when >= 3 failed logins in 5 min

def sh(cmd, timeout=30):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=timeout).stdout
    except subprocess.TimeoutExpired:
        return ""

def lines_since(container, path, key, st):
    out = sh(f"docker exec {container} sh -c 'wc -l < {path}'").strip()
    n = int(out) if out.isdigit() else 0
    start = st.get(key, n if key not in st else 0)          # first run: start at end (no history dump)
    if n < start: start = 0                                  # log rotated / container recreated
    st[key] = n
    if n == start: return []
    return sh(f"docker exec {container} sh -c \"sed -n '{start+1},{n}p' {path}\"").splitlines()

def main():
    st = json.load(open(STATE)) if os.path.exists(STATE) else {}
    first = not st
    now = datetime.datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S%z")
    ev = []
    for l in lines_since("router", "/var/log/suricata/eve.json", "eve", st):
        try: j = json.loads(l)
        except Exception: continue
        if j.get("event_type") == "alert":
            a = j["alert"]
            if a["signature_id"] in (2200074,): continue        # checksum-offload artefact
            ev.append(f"IDS  {j['timestamp'][:23]} sid={a['signature_id']} p{a.get('severity')} {a['signature'][:70]} | {j.get('src_ip')} -> {j.get('dest_ip')}:{j.get('dest_port')}")
    for l in lines_since("router", "/var/log/ulog/netfilter_log.json", "ulog", st):
        try: j = json.loads(l)
        except Exception: continue
        if "DROP" in j.get("oob.prefix", ""):
            ev.append(f"FW   {j.get('timestamp','')[:19]}Z DROP {j.get('src_ip')} -> {j.get('dest_ip')}:{j.get('dest_port')}")
    for l in lines_since("router", "/var/log/arpmon/events.json", "arp", st):
        try: j = json.loads(l)
        except Exception: continue
        ev.append(f"ARP  {j['timestamp']} {j['event']} {j['ip']} mac={j['mac']} {('old='+j['old_mac']) if 'old_mac' in j else ''} iface={j.get('iface')}")
    for l in lines_since("router", "/var/log/flask/flask-stderr.log", "fwui", st):
        if "/login" in l and "POST" in l:
            ok = '" 302' in l
            ev.append(f"AUTH firewall-UI login {'SUCCESS' if ok else 'FAILED'}: {l.strip()[:110]}")
    plc_log = sh("docker logs plc 2>&1 | grep -a 'POST /login'").splitlines()
    k = st.get("plclogin", len(plc_log) if first else 0)
    if len(plc_log) < k: k = 0
    for l in plc_log[k:]:
        ok = '" 302' in l
        ev.append(f"AUTH PLC-web login {'SUCCESS' if ok else 'FAILED'}: {l.strip()[:110]}")
    st["plclogin"] = len(plc_log)
    # HMI (Scada-LTS) logins: Tomcat access log, POST /login.htm (302 = success, 200 = failure)  (CL-21)
    hmi_log = sh("docker exec HMI sh -c \"cat /usr/local/tomcat/logs/localhost_access_log.*.txt 2>/dev/null | grep -a 'POST /login.htm'\"").splitlines()
    k = st.get("hmilogin", len(hmi_log) if first else 0)
    if len(hmi_log) < k: k = 0
    for l in hmi_log[k:]:
        ok = '" 302' in l
        ev.append(f"AUTH HMI login {'SUCCESS' if ok else 'FAILED'}: {l.strip()[:110]}")
    st["hmilogin"] = len(hmi_log)
    # CL-35: failed-login burst alert (no lockout exists anywhere, V15)
    tnow = datetime.datetime.now().timestamp()
    fails = [t for t in st.get("fails", []) if tnow - t < FAIL_WINDOW_S]
    fails += [tnow] * sum(1 for e in ev if e.startswith("AUTH") and "FAILED" in e)
    if len(fails) >= FAIL_THRESHOLD and len(fails) > st.get("fails_alerted", 0):
        ev.append(f"AUTH ALERT {len(fails)} failed logins in the last {FAIL_WINDOW_S//60} min (no lockout exists - V15)")
        st["fails_alerted"] = len(fails)
    if len(fails) < FAIL_THRESHOLD: st["fails_alerted"] = 0
    st["fails"] = fails
    act = sh("docker exec plc cat /workdir/webserver/active_program").strip()
    sha = sh(f"docker exec plc sha256sum /workdir/webserver/st_files/{act}").split()[:1]
    sha = sha[0] if sha else "?"
    progs = sh("docker exec plc python3 -c \"import sqlite3;c=sqlite3.connect('/workdir/webserver/openplc.db');print(c.execute('select count(*),max(date_upload) from Programs').fetchone())\"").strip()
    integ = "MATCHES backup" if sha == BASELINE_PROGRAM_SHA else "DIFFERS FROM BACKUP"
    if sha != st.get("plcsha") or progs != st.get("progs"):
        ev.append(f"PLC  program={act} sha256={sha[:16]}.. {integ}; Programs table (count,last_upload)={progs}")
    st["plcsha"], st["progs"] = sha, progs
    iface = next((l.split()[1] for l in sh("docker exec router ip -o -4 addr show").splitlines() if "192.168.90.200" in l), "eth1")
    dump = sh(f"docker exec router timeout 5 tcpdump -nn -l -i {iface} -c 50 'tcp src port 502 and src host 192.168.95.2'", 15)
    resp = str(sum(1 for l in dump.splitlines() if "length" in l and "length 0" not in l))
    healthy = sh("cd /home/student/grfics && docker compose ps --format '{{.Status}}' | grep -c healthy").strip()
    # CL-35: read-only FC4 read of pressure/level from the HMI (the baseline Modbus client), after the traffic sample
    sh(f"docker exec HMI test -f /tmp/hmi_read_pl.sh || docker cp {BASE}/tools/soc/hmi_read_pl.sh HMI:/tmp/hmi_read_pl.sh")
    pl = sh("docker exec HMI bash /tmp/hmi_read_pl.sh", 10).split()
    if len(pl) == 2 and all(x.isdigit() for x in pl):
        p, l = int(pl[0]), int(pl[1])
        inband = P_BAND[0] <= p <= P_BAND[1] and L_BAND[0] <= l <= L_BAND[1]
        proc = f"PROCESS p={p*3200/65535:.1f}kPa l={l*100/65535:.1f}% {'IN BAND' if inband else 'OUT OF BAND'}"
        state = "in" if inband else "out"
    else:
        proc, state = "PROCESS read ERR", "err"
    if state != st.get("band", "in"):
        ev.append(f"PROC {'process back IN BAND' if state == 'in' else 'process OUT OF BAND (+/-1 % of baseline)' if state == 'out' else 'process values UNREADABLE'}: {proc}")
    st["band"] = state
    plant = f"PLANT HMI<-PLC responses/5s={resp or '?'} healthy={healthy}/5 | PLC program integrity: {integ} | {proc}"
    json.dump(st, open(STATE, "w"))
    block = [f"===== SOC check {now} ({'initialised - history skipped' if first else str(len(ev)) + ' new events'}) =====", plant] + ev
    with open(LOG, "a") as f: f.write("\n".join(block) + "\n")
    print("\n".join(block))

if __name__ == "__main__":
    main()
