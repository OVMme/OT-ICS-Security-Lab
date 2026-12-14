# 4. Detection Engineering

## 4.1 Built-in IDS configuration (router, Suricata 7.0.10)

- Suricata runs as `suricata -i eth1`, so it watches **only the router's DMZ-facing interface** (192.168.90.200).
- `HOME_NET` covers all RFC 1918 ranges, and `MODBUS_CLIENT` = `MODBUS_SERVER` = `$HOME_NET`.
- Rules are loaded from every `*.rules` file in `/etc/suricata/rules`. The UI's "Custom Suricata Rules" box writes `local.rules` and reloads Suricata with `USR2`.
- Before this work there were 5 live alerts, none of them Modbus-related.

| Built-in rule (SID) | What it detects | Gap / false positives |
|---|---|---|
| 9000001 GRFICS "Modbus Write Command Detected" | Any Modbus write to `$MODBUS_SERVER`:502 | **False positive:** fires on every legitimate HMI set-point change (proven offline, test T1). Priority 3 only. Cannot distinguish authorized from unauthorized sources or addresses |
| 9000002–9000004 GRFICS value mismatch | Response that does not echo the write request; wrong coil/discrete read length | Only malformed or spoofed responses. Normal-looking malicious writes are not flagged |
| 2250001–2250009 Suricata Modbus events (2250008 disabled by GRFICS) | Protocol anomalies: bad protocol ID, length, function code, exception code, request flood | Well-formed attacks. A forged write from a normal Modbus client is protocol-correct |
| Quickdraw 73–77 | Diagnostic FC8 sub-functions, FC43 device ID, FC17 report server | Fire for any client; blind to plain read/write attacks |
| Quickdraw 78–79 "Unauthorized Read/Write Request to a PLC" | Requests from a host **not** in `$MODBUS_CLIENT` | **Structural false negative:** `$MODBUS_CLIENT` contains all private addresses, so these rules can never fire in this lab |
| Quickdraw 80–83, 91–92 | Oversized frames, non-Modbus traffic on 502, busy/ack exceptions, point/function-code scans | Scans that cause no exceptions; slow reconnaissance |
| Quickdraw 97–101 (Schneider FC90) | Modicon ladder upload/download | Not relevant: OpenPLC program upload uses HTTP 8080, not Modbus |

**Built-in rules that never load.** Since boot, Suricata has rejected about 30 built-in signatures:
- all HTTP2 event rules;
- the BACnet, DNP3, Omron FINS, Siemens S7 and Modicon Quickdraw rules, whose variables (`S7_CLIENT`, `FINS_CLIENT`, `BACNET_CLIENT`, `MODICON_CLIENT`) are undefined in `suricata.yaml`;
- the Quickdraw rule "Non-Modbus Communication on TCP Port 502".

The IDS still reports "Running", so these detections are silently off: a hidden false negative. **Fix:** define the variables (or remove the rules) and alarm on rule-load errors. Evidence: [`T4_02`](../evidence/workstreams/T4_02_suricata_parse_errors_since_boot.txt).

**Why the built-in rules are not enough.** None of them knows the plant baseline: one client, one server, no writes in normal operation. They alert on everything (9000001) or on nothing that matters (Quickdraw with all-private variables). None flags writes to the safety-critical points: coil 40 `run_bit`, coil 0 `manual_mode` and the internal set-points.

## 4.2 Custom rules v2 (CL-12)

File: [`config/suricata/ot_custom_v2.rules`](../config/suricata/ot_custom_v2.rules)

| SID | Rule | Derived from |
|---|---|---|
| 9100001 C1 | Modbus **write** to the PLC from any source except the HMI (192.168.90.107) | Baseline: the HMI is the only Modbus client (V1, V2, V3) |
| 9100002 C2 | New TCP connection (SYN) to PLC:502 from any host except the HMI. The IDS sees the SYN on eth1 even when the firewall drops it | Unauthorized device (scenario S4) |
| 9100003 C3 | FC5/FC15 write starting at coil 0 (`manual_mode`) or coil 40 (`run_bit`), **from any source including the HMI** | Plant stop or manual takeover: safety-critical |
| 9100004 C4 | FC6/FC16 write to holding register ≥ 1024 (OpenPLC `%MW`: `pressure_sp`, `level_sp` …), any source | Hidden set-points the HMI never polls |

**Engineering note.**
- Suricata 7.0.10's `modbus: access write …, address N` option matched **none** of the FC5/FC6 single writes in offline tests, although it worked for FC16. Variants: [`c3_variants.rules`](../config/suricata/c3_variants.rules).
- C3 and C4 therefore match MBAP byte offsets instead: function code at byte 7, start address at bytes 8–9.
- **Known limitation:** an FC15 multi-coil write that starts *below* coil 40 but covers it is not caught by C3. C1 still catches it if it comes from a non-HMI host.

## 4.3 Testing v2

**Offline.** A separate `suricata -r` instance with its own log directory replayed the test captures; the live IDS was not touched. The test capture was synthetic: built offline and never sent to the plant.

| Test | Traffic | C1 | C2 | C3 | C4 | 9000001 | Verdict |
|---|---|---|---|---|---|---|---|
| Baseline (5 min real) | HMI polling | 0 | 0 | 0 | 0 | 0 | No false positives |
| T1 | HMI FC6 HR10 = 1000 (operator-like) | – | – | – | – | ✔ | Custom rules silent ✔; built-in false positive |
| T2 | 192.168.90.50 FC5 coil 40 OFF | ✔ | ✔ | ✔ | – | ✔ | Detected ✔ |
| T3 | 192.168.90.50 FC3 read | – | ✔ | – | – | – | Reconnaissance detected ✔ |
| T4 | EWS FC16 HR1026 = 60000 | ✔ | ✔ | – | ✔ | ✔ | Detected ✔ |
| T5 | HMI FC6 HR1026 | – | – | – | ✔ | ✔ | Detected ✔ (the HMI never needs this) |
| T6 | 192.168.90.50 FC15 coil 0 | ✔ | ✔ | ✔ | – | ✔ | Detected ✔ |

Replaying the router capture also produced 1,346 "TCPv4 invalid checksum" alerts (SID 2200074). They are an artefact of capturing on the router (checksum offload) and do not appear in the live IDS.

**Live (CL-13).** No-op writes were sent from the HMI's own address. Each value was read first and written only if it matched; the read-back afterwards was identical.

| Write | Custom alert | Latency | Built-in 9000001 |
|---|---|---|---|
| W1 FC6 HR10 = 0 (operator set-point) | none (no false positive) ✔ | – | fired |
| W2 FC5 coil 40 = ON (`run_bit`) | **C3** ✔ | 2 ms | fired |
| W3 FC6 HR1026 = 55295 (`pressure_sp`) | **C4** ✔ | 1 ms | fired |

C1 and C2 stayed correctly silent (source = HMI). C3 and C4 alerted twice per write (packet + stream match). That was fixed in v3. Evidence: [`T4_03b`](../evidence/workstreams/T4_03b_CL13_live_test_alerts.txt), [`evidence/ids-tests/`](../evidence/ids-tests/).

## 4.4 Custom rules v3 (CL-30)

File: [`config/suricata/ot_custom_v3.rules`](../config/suricata/ot_custom_v3.rules). Seven signatures in six families.

| SID | Name | Detects | Priority |
|---|---|---|---|
| 9100001 | C1 | Modbus write to the PLC from a non-HMI source | 1 |
| 9100002 | C2 | Connection attempt into the ICS zone, on any port, from a non-baseline DMZ host. Fires even when the firewall blocks it | 2 |
| 9100003 | C3 | Write to coil 0 `manual_mode` or coil 40 `run_bit` (manual takeover / plant stop) | 1 |
| 9100004 | C4 | Write to the PLC's internal set-points (holding register ≥ 1024) | 1 |
| 9100005 | C5 | HMI opens a connection to an ICS host other than the PLC | 2 |
| 9100007 | C5b | HMI opens a connection to the PLC on a port other than 502 | 2 |
| 9100006 | C6 | Operator set-point write HR10–13: check against the change register | 2 |

**Changes from v2:**
- **C2 widened** to every DMZ host except the HMI and every ICS destination and port. In S4, the attempts on 8080 and 5900 had been visible only in the firewall log.
- **C3, C4 and C6 de-duplicated** with `flow:…,no_stream`, so each write packet alerts once instead of producing a packet + stream double.
- **C5/C5b added** to detect an HMI that starts behaving unlike an HMI.
- **C6 added** to close the S1 gap: an operator set-point write previously raised only the priority-3 built-in alert.
- A `threshold` (one alert per source per 5 s) was tried first and **rejected**: it hid the second distinct coil write in test T6.
- C2 covers DMZ sources only. EWS traffic to the PLC never crosses the router; it is covered by C1/C4 on the payload and by the program-hash check.

**Offline replay** (separate instance; live IDS untouched):

| Capture | v2 custom alerts | v3 custom alerts | Verdict |
|---|---|---|---|
| Baseline, 5 min of normal HMI polling | 0 | **0** | No false positives |
| PLC restart (restore, new HMI session) | 0 | **0** | No false positives |
| S1 incident (HR10 + coil 0 writes from the HMI) | C3 ×2 (duplicate), **HR10 missed** | **C6 ×1, C3 ×1** | Gap closed, duplicate removed |
| S4 incident (.66 → PLC 502, PLC 8080, EWS 5900) | C2 on 502 only | **C2 on 502, 8080 and 5900** | All three attempts visible |
| Synthetic T1–T6 | T1 missed; duplicates | T1 → **C6**; T2/T6 → C1+C2+C3 once each; T3 → C2; T4 → C1+C4; T5 → C4 | All 6 detected, one alert per write |

**Live load (02:40:13):**
- Suricata reported "rule reload complete" with 415 signatures. The ~30 built-in rule errors are pre-existing and unchanged.
- The deployed file's SHA-256 matched the repository file (`409acd63…` at the time of deployment, before the project code in rule messages was replaced; see [evidence/README](../evidence/README.md)).

**Live verification (02:40:23–02:40:35).** No-op writes were sent from the HMI address; the read-back was identical and the plant stayed healthy.

| Write | Custom alert | Latency | Priority | Built-in 9000001 |
|---|---|---|---|---|
| FC6 HR10 (operator set-point) | **C6** 9100006 | < 1 ms | 2 | yes (p3) |
| FC5 coil 0 (manual mode) | **C3** 9100003, single | < 1 ms | 1 | yes |
| FC6 HR1026 (`pressure_sp`) | **C4** 9100004, single | 6 ms | 1 | yes |

![Custom IDS rules and live alerts](images/ids_custom_rules_alerts.png)

**Rollback:**

```bash
docker cp config/suricata/ot_custom_v2.rules router:/etc/suricata/rules/local.rules && docker exec router pkill -USR2 Suricata-Main
```

## 4.5 SOC watcher

[`tools/soc/soc_watch.py`](../tools/soc/soc_watch.py) is a read-only correlation script for a lab without a SIEM. Each run appends one timeline of **new** events since the previous run.

| Source | How it is read | Event |
|---|---|---|
| IDS | Suricata `eve.json` alerts | `IDS` line with SID, priority, source → destination |
| Firewall | ulog JSON (`FW DROP`) | `FW` line per drop |
| ARP monitor | `/var/log/arpmon/events.json` | `ARP new_station` / `changed_mac` |
| Logins | PLC web log, firewall-UI log, Scada-LTS access log (`POST /login`: 302 = success, 200 = failure) | `AUTH … SUCCESS/FAILED`; **`AUTH ALERT` on ≥ 3 failures within 5 minutes** (CL-35) |
| PLC program integrity | SHA-256 of the running program vs. the approved backup; Programs-table count | `MATCHES backup` / `DIFFERS FROM BACKUP` |
| Plant health | HMI ← PLC response count over a 5 s passive sample; container health | `PLANT … healthy=5/5` |
| Process band (CL-35) | One read-only Modbus FC4 read of IR108–109 from the HMI (the baseline client) | `PROC process OUT OF BAND` / `back IN BAND` |

**Design points:**
- Nothing on the plant is changed. The script only uses `docker exec … cat/grep/sha256sum`, a 5 s passive capture and one 2-register FC4 read.
- `SOC_WATCH_STATE` and `SOC_WATCH_LOG` give each observer an independent state file, so one console's checks cannot "consume" another console's events (CL-21).
- [`soc_monitor_loop.sh`](../tools/soc/soc_monitor_loop.sh) is the observer console. It runs the watcher continuously (a check about every 13 s), marks new events with `>>>`, and keeps a rolling packet capture on the router's DMZ interface (5 × 20 MB, persistent HMI session excluded).
- The process-band check was added after finding V20. A plant upset went unnoticed for about 90 minutes because the watcher only checked container health and traffic counts.
- **Test before deployment (CL-35):** a normal run reported IN BAND; a forced out-of-band copy raised `PROC process OUT OF BAND`; returning to the real band raised `back IN BAND`; three seeded failures raised exactly one `AUTH ALERT`.

![SOC watcher detecting a PLC program change](images/soc_detection_plc_program_change.png)

## 4.6 Blind spots

| Not visible to the IDS | Why | Risk | How to cover it |
|---|---|---|---|
| PLC ↔ field I/O Modbus (every 100 ms) | Same ICS subnet, never routed; 0 packets at the router | Forged valve commands from a compromised EWS go unseen | SPAN/mirror port or network TAP on the ICS switch feeding a second sensor; host sensor on the PLC |
| EWS → PLC (program upload over HTTP 8080, Modbus 502) | Same subnet | Malicious logic upload (S3) unseen by the IDS | Same TAP; **PLC program-hash check** (in place, run by the watcher); file-integrity monitoring (e.g. Wazuh agent) |
| Traffic on the router's ICS interface (eth0), incl. ICS → router UI/DNS | Suricata is bound to eth1 only | Attacks on the firewall from the ICS side | Add eth0 to the capture interfaces |
| Logins and configuration changes (PLC, HMI, firewall UI, EWS OS) | Application events, not network signatures | Default-password use (S2), rule tampering | SIEM collecting authentication logs. Today the watcher's `AUTH` lines cover the PLC, firewall UI and HMI. EWS VNC authentication events are logged locally since CL-24 |
| Encrypted / VPN traffic (WireGuard 51820/udp on the router) | Decrypted inside the router, not on eth1 | Remote-access misuse | Log VPN sessions; inspect the decrypted interface |
| ~30 built-in rules (S7, DNP3, BACnet, FINS, HTTP/2) | Undefined variables; never loaded | Silent false negatives | Fix the variables; alarm on rule-load errors |
| Process values | Not a network signature | Process upset or sensor spoofing | **Band check added (CL-35)**; also needed as an HMI/historian alarm |
| Docker admin bridge 172.18.0.0/16 | Lab infrastructure that bypasses the router | Lab artefact | Outside plant scope; documented |

Incident S3 confirmed the second row in practice: a program change was invisible to the IDS and was caught only by the hash check.

## 4.7 Continuous monitoring design (CL-31, not installed)

The integrity check and event review run only while an analyst has the watcher open. In S3, the change was found 18 s after the PLC restart only because a check happened to run. OTCC 2-11-1-3 (continuous review), 2-11-1-5 (upload detection) and 1-5-3-5 (automated change detection) call for automation.

**Design** (prepared, **not installed**):
- A root-owned copy of the read-only watcher (`/usr/local/sbin/otlab_soc_watch.py`). The service deliberately does not run the copy on the shared folder, because anyone who can write to that folder would then get root.
- A systemd oneshot service plus a timer that runs it every 60 s with its own state file:

```ini
# /etc/systemd/system/otlab-soc-continuous.service
[Service]
Type=oneshot
Environment=SOC_WATCH_STATE=/root/.soc_watch_state_continuous.json
Environment=SOC_WATCH_LOG=/var/log/otlab_soc_continuous.log
ExecStart=/usr/bin/python3 /usr/local/sbin/otlab_soc_watch.py

# /etc/systemd/system/otlab-soc-continuous.timer
[Timer]
OnBootSec=2min
OnUnitActiveSec=60s
[Install]
WantedBy=timers.target
```

**Install and roll back:**

```bash
sudo install -o root -g root -m 755 tools/soc/soc_watch.py /usr/local/sbin/otlab_soc_watch.py
sudo systemctl daemon-reload && sudo systemctl enable --now otlab-soc-continuous.timer
# rollback
sudo systemctl disable --now otlab-soc-continuous.timer
sudo rm /etc/systemd/system/otlab-soc-continuous.* /usr/local/sbin/otlab_soc_watch.py && sudo systemctl daemon-reload
```

The remaining gap is **alert forwarding**: a notification to an on-call analyst with a response target ([Recommendations](09-recommendations-and-lessons.md)).
