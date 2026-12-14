# 3. Network Hardening

All changes on this page were made while the plant was running. Each has an entry in the [change register](08-change-register.md).

## 3.1 Rollback plan (in place before any change)

| Item | Detail |
|---|---|
| VM snapshots | `baseline` (CL-04, 17 Nov 23:35), live `pre-task3` (CL-06, 18 Nov 00:20), `pre-plc-restore` (CL-14), `pre-cl10` (CL-20), final snapshot (CL-38) |
| PLC program backup | File copy of the running program `326339.st` (SHA-256 `6f740158…`), `mbconfig.cfg` and the Programs table. Identical logic to the EWS build output. Checksums: [`evidence/plc-backup/`](../evidence/plc-backup/) |
| Firewall configuration | `config.json` saved before every step: [`config/firewall/history/`](../config/firewall/history/) (password hash redacted) |

OpenPLC has no program-download route; the full route list was checked. The backup is therefore verified by hash: the running program matches the backup ([`T3_08`](../evidence/workstreams/T3_08_PLC_program_hash_vs_backup.txt)).

## 3.2 Zones and conduits (IEC 62443 view)

| Zone | Network | Members |
|---|---|---|
| ICS (control) | 192.168.95.0/24 | PLC, six field I/O devices, EWS, simulation |
| DMZ (supervisory) | 192.168.90.0/24 | HMI |
| Conduit | – | The router/firewall: the only path between the zones |

**Required flows, derived from the baseline:**

| Flow | Purpose | Crosses the firewall? |
|---|---|---|
| HMI 192.168.90.107 → PLC 192.168.95.2 TCP/502 | Operator polling (FC1/3/4 every 2 s) and set-point writes (FC6/16) | **Yes**: allow |
| EWS 192.168.95.5 → HMI 192.168.90.107 TCP/8080 | Engineering configuration of the HMI | **Yes**: allow, engineering only |
| PLC ↔ field I/O 192.168.95.10–15 TCP/502 | Control loop, 100 ms | No (same subnet) |
| EWS → PLC TCP/8080 (program upload) | Engineering | No (same subnet) |
| Hosts → router DNS 53 / UI 5000 | Router services | Router INPUT chain, not governed by FORWARD rules (V4, V10) |

## 3.3 Firewall rules

**Method.**
- **No password needed:** the product's own configuration store (`/etc/firewall/config.json`) was edited and applied by its own code (`_apply_rules_now`). Only the web-UI process was restarted (`supervisorctl restart flask`), so no UI login was required.
- **No interruption:** routing, Suricata and DNS kept running throughout.
- **Order of work:** add R1 and R2 → verify the HMI still polls → delete allow-all → verify → add R3 → verify. The predefined abort condition was HMI values frozen for more than 10 s.

| Order | Action | Source | Destination | Port | Change |
|---|---|---|---|---|---|
| R1 | ACCEPT | 192.168.90.107/32 (HMI) | 192.168.95.2/32 (PLC) | tcp/502 | CL-07 |
| R2 | ACCEPT | 192.168.95.5/32 (EWS) | 192.168.90.107/32 (HMI) | tcp/8080 | CL-07 |
| R3 | DROP (logged) | 192.168.95.0/24 | any | all | CL-09 |
| – | TEMP allow-all | 0.0.0.0/0 | 0.0.0.0/0 | all | **deleted, CL-08** |

**How the generated chain treats unmatched traffic:**

```
ESTABLISHED,RELATED accept → INVALID drop → user rules → built-in "-s 192.168.95.0/24 ACCEPT" → LOGDROP
```

Without R3, anything started from the ICS would still be allowed anywhere. R3 closes that gap. Everything else is logged and dropped.

**Live chain after CL-09:**

```
-P FORWARD DROP
-A FORWARD -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
-A FORWARD -m conntrack --ctstate INVALID -j DROP
-A FORWARD -s 192.168.90.107/32 -d 192.168.95.2/32 -p tcp -m tcp --dport 502 -j ACCEPT
-A FORWARD -s 192.168.95.5/32 -d 192.168.90.107/32 -p tcp -m tcp --dport 8080 -j ACCEPT
-A FORWARD -s 192.168.95.0/24 -j LOGDROP
-A FORWARD -s 192.168.95.0/24 -j ACCEPT
-A FORWARD -j LOGDROP
```

**Why R3 is safe.** The PLC and the field devices never open connections across the firewall, and replies to HMI requests are matched first by `ESTABLISHED`. Every rule uses exact host addresses except the logged DROP in R3.

![Firewall rules R1–R3 in the router UI](images/firewall_rules.png)

## 3.4 Verification, before and after (tested from both sides)

TCP probe results:
- **OPEN:** connected.
- **REFUSED:** reached the host, so the firewall let it through.
- **TIMEOUT:** dropped.

| From → To | Purpose | Before (00:32) | After CL-08 (00:34) | After CL-09 (00:36) | Expected |
|---|---|---|---|---|---|
| HMI → PLC :502 | Needed (R1) | OPEN | OPEN | **OPEN** | allow ✔ |
| HMI → PLC :8080 (admin web) | Not needed | OPEN | TIMEOUT | **TIMEOUT** | block ✔ |
| HMI → EWS :5900 (VNC) | Not needed | OPEN | TIMEOUT | **TIMEOUT** | block ✔ |
| HMI → field I/O .10 :502 | Not needed | OPEN | TIMEOUT | **TIMEOUT** | block ✔ |
| EWS → HMI :8080 | Needed (R2) | OPEN | OPEN | **OPEN** | allow ✔ |
| EWS → HMI :8081 (any other) | Not needed | REFUSED (passed) | REFUSED (passed) | **TIMEOUT** | block ✔ |
| EWS → PLC :8080 / :502 | Same zone | OPEN | OPEN | **OPEN** | unchanged ✔ |

Every blocked probe produced a `FW DROP` entry in the firewall log ([`fw_drop_summary.txt`](../evidence/network-hardening/fw_drop_summary.txt)). Evidence: [`T3_01`–`T3_05`](../evidence/workstreams/).

**Process impact.** The 5-minute comparison (00:37–00:42) was made against the baseline capture, and the plant was checked after every step: 5/5 containers healthy and PLC → HMI responses at the baseline rate.

| Metric | Baseline | After CL-07 to CL-09 |
|---|---|---|
| Modbus client / server / unit | HMI / PLC / 1 | HMI / PLC / 1 |
| HMI TCP session (source port) | 43138 | **43138: the same session survived all three changes** |
| Poll cycle | FC1+FC3+FC4 every 2.000 s | FC1+FC3+FC4 every 2.000 s |
| Exceptions | 0 | 0 |
| Reactor pressure (raw IR108, mean) | 55,255 (≈ 2,698 kPa) | 55,258 (≈ 2,698 kPa) |
| Reactor level (raw IR109, mean) | 28,843 (≈ 44.0 %) | 28,838 (≈ 44.0 %) |

Both values sit on the PLC set-points (`pressure_sp` 55295, `level_sp` 28835), so the change had **no process impact**. Statistics: [`T3_modbus_after_firewall_stats.md`](../evidence/modbus-baseline/T3_modbus_after_firewall_stats.md), [`T3_process_stability_compare.txt`](../evidence/network-hardening/T3_process_stability_compare.txt).

**Not shown as conduits:**
- intra-ICS traffic (EWS ↔ PLC :8080/:502, PLC ↔ field I/O), which stays on the local subnet and never crosses the firewall;
- the VM's admin access over the Docker bridge 172.18.0.0/16.

## 3.5 PLC least functionality (CL-11)

The OpenPLC settings were verified from the settings database and the settings page (`T3_07`, `T3_09`):

| Setting | State |
|---|---|
| Modbus 502 | **Enabled, kept** (the HMI depends on it) |
| DNP3 | Disabled |
| EtherNet/IP | Disabled |
| S7 (snap7) | Disabled |
| Persistent storage | Disabled |

The port scan agrees: only 502 and 8080 are open. The firewall now limits the PLC admin web (8080) to the ICS zone.

## 3.6 Credential rotation and verification

**Accounts in scope** (read-only inspection; secrets masked):

| # | System | Account | Credential storage | Lockout on failed logins? | Survives container re-creation? |
|---|---|---|---|---|---|
| A1 | PLC – OpenPLC web (8080) | `openplc` (only user) | `openplc.db`, table `Users`, **plain text** (finding V12) | No | Yes (volume) |
| A2 | Firewall/IDS web UI (router :5000) | `admin` (only user) | `config.json`, salted hash | No | Yes (volume) |
| A3 | HMI – Scada-LTS | `admin` (the other accounts are disabled and non-admin) | MySQL `scadalts.users` | No setting found | Yes (volume) |
| A4 | EWS – Linux user | `engineer` (full sudo) | `/etc/shadow` in the container | n/a | **No**: repeat after any container re-creation |
| A5 | Analyst VM | `student` (sudo) | `/etc/shadow` of the VM | No `pam_faillock` | Yes |
| A6 | EWS remote desktop (VNC 5900 / noVNC 6080) | – | No password existed | – | See §3.7 |
| A7 | Firewall-UI session-signing key | (not a password) | `FWUI_SECRET_KEY` = public placeholder | – | See §3.8 |

**Not in scope:**
- `root` inside the containers, which has no password login;
- MariaDB `root` in the HMI container: socket authentication for container root, listening on 127.0.0.1 only (informational finding V13);
- Windows host accounts.

**Password policy:**
- At least 14 characters.
- Unique per system.
- Generated by a password manager, or a passphrase of four or more random words.
- The firewall UI itself enforces only 6 characters (finding V16).

**Procedure:**
1. `cl10_verify.sh snapshot` stored keyed fingerprints of each stored credential field.
2. An authorized team member set each new password through the product's own interface (`passwd` for the OS accounts).
3. `cl10_verify.sh check` reported `CHANGED` / `UNCHANGED`.

At no point was a password displayed, typed by tooling, or stored.

| Account | Changed | Verified CHANGED | First login with the new password (CL-37) |
|---|---|---|---|
| A1 PLC | 13:36–13:37 | 13:37:30 | 19:10:26 |
| A2 Firewall UI | 13:43–13:46 | 13:46:27 (R1–R3 still loaded) | 19:11:18 |
| A3 HMI | 14:11–14:14 | 14:14:13 | 19:26:10 |
| A4 EWS `engineer` | 14:16–14:19 | 14:19:54 | ~18:16 (`su` prompt) |
| A5 VM user | 14:16–14:19 | 14:19:54 | 14:42:05 (`sudo` for the observer console) |
| A6 EWS VNC (after CL-24) | 15:06–15:07 | `PASSWORD SET` 15:07 | 19:12:13 |

Evidence: [`T6_09`–`T6_13`](../evidence/workstreams/). Scenario S2 confirmed that the old defaults are rejected ([IR-02](05-incident-response.md#ir-02--login-attempt-with-the-old-default-password-scenario-s2)).

**Persistence caveat (V17).** The PLC image ships `openplc_default.db` with the vendor default login. If the PLC volume is ever re-created, the password **silently reverts to the default**. Re-check the PLC login after any volume re-creation.

**Credential recovery procedures.** These run as root on the VM. The administrator types the new value at a hidden prompt, and nothing is stored.
- **OpenPLC:**
  ```bash
  sudo docker exec -it plc python3 -c "import sqlite3,getpass;c=sqlite3.connect('/docker_persistent/openplc.db');c.execute('update Users set password=? where username=?',(getpass.getpass(),'openplc'));c.commit()"
  ```
- **Firewall UI:**
  ```bash
  sudo docker exec -it router python3 -c "import json,getpass;from werkzeug.security import generate_password_hash as g;p='/etc/firewall/config.json';c=json.load(open(p));c['users'][0]['password_hash']=g(getpass.getpass());json.dump(c,open(p,'w'),indent=2)"
  ```
  Then run `sudo docker exec router supervisorctl restart flask`.
- **EWS / VM:** run `passwd` as root.
- **Scada-LTS:** restore a snapshot, or replace the stored hash using the product's own hash format (CL-44).

## 3.7 EWS remote-desktop password (CL-24, finding V3)

`x11vnc` ran without `-rfbauth`, so anyone who reached EWS:5900 or the noVNC page had the engineer's desktop, including the PLC programming tools.

**Plant impact:** none. The EWS is not in the control loop, and restarting x11vnc only disconnects open viewers.

**Steps:**
1. Set the password. The authorized user types it twice:
   ```bash
   sudo docker exec -it EWS sh -c 'mkdir -p /root/.vnc && x11vnc -storepasswd /root/.vnc/passwd'
   ```
2. Enable authentication:
   ```bash
   sudo docker exec EWS sh -c "cp /etc/supervisor/conf.d/supervisord.conf /etc/supervisor/conf.d/supervisord.conf.bak_CL24 && sed -i 's#-rfbport 5900#-rfbauth /root/.vnc/passwd -rfbport 5900#' /etc/supervisor/conf.d/supervisord.conf && supervisorctl reread && supervisorctl update x11vnc"
   ```
3. **Result (15:07):** the RFB handshake offers only VNC-password authentication (security type 2) ([`T6_04`](../evidence/workstreams/T6_04_CL24_EWS_VNC_auth_verification.txt)).

**Rollback:**

```bash
sudo docker exec EWS sh -c "cp /etc/supervisor/conf.d/supervisord.conf.bak_CL24 /etc/supervisor/conf.d/supervisord.conf && supervisorctl reread && supervisorctl update x11vnc"
```

**Limits:**
- The EWS has no volume, so the setting is lost if the container is re-created; the permanent fix belongs in the image or compose file.
- VNC passwords are limited to 8 characters.
- VNC is unencrypted, with no MFA and no session time limit.
- Full sudo for `engineer` remains.

## 3.8 Firewall-UI session-signing key (CL-23, finding V4) – open

The firewall/IDS web UI signs its sessions with `FWUI_SECRET_KEY`. In this lab that key is the **public placeholder** from the official compose file, so anyone who knows it can craft a valid admin session **without any password**. Changing the admin password (CL-10) does not, on its own, protect the firewall rules.

| Option | How | Plant impact | Persistence | Decision |
|---|---|---|---|---|
| A | New random key in a root-only `.env`, referenced by the compose file, then `docker compose up -d router` (re-creates the router) | **Routing, IDS and DNS stop for ~10–30 s** (planning estimate); the HMI loses PLC data for that time. Suricata `local.rules` and the router logs live inside the container and must be re-loaded | Permanent | **Recommended:** maintenance window |
| B | New random key on the router's persistent config volume, a one-line UI code change to read it, then restart only the UI process | None expected | Survives restarts; lost if the router is re-created | Attempted 01:58 and **stopped**: only an unused key file was created and the code change did not run |

**Status:** not implemented; V4 remains open.

**Permanent fix:**
1. Apply option A in a maintenance window.
2. Re-load [`config/suricata/ot_custom_v3.rules`](../config/suricata/ot_custom_v3.rules).
3. Re-check the firewall rules from `config.json`, which survives because it is on a volume.

## 3.9 Recovery time (PLC program restore, CL-15)

**Procedure:** stop the runtime → compile → restart the PLC → wait until the plant is back in its process band for 5 consecutive readings.

| Run | Recovery time | Pressure dip | Notes |
|---|---|---|---|
| Planned restore (CL-15) | **38.3 s** | −2.6 % | Runtime stop 0.4 s, compile 4.9 s, PLC restart 15.9 s, Modbus answering 18.3 s |
| During incident S3 (CL-19) | **58.1 s** | −5.0 % | Second PLC restart within ~90 s |

Evidence: [`T4_04`](../evidence/workstreams/T4_04_plc_restore_recovery_time.txt), [`evidence/incidents/S3/`](../evidence/incidents/S3/).

**Lesson:** a program restore is itself a small process upset. Plan restores in a maintenance window, and never perform two restarts back to back.
