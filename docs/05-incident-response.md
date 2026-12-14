# 5. Incident Response Exercises (S1–S4)

**Exercise date:** 18 Nov 2026 · **Times:** UTC+3. Router log timestamps (UTC) are converted (+3 h).

## 5.1 Exercise design

**Scenarios:**

| # | Scenario | Safe way to create it | Expected detection | Containment | Recovery |
|---|---|---|---|---|---|
| S1 | Unplanned write reaches the PLC outside a change window | No-op writes from the HMI address (each value read, then written back unchanged). Kit: [`S1_unplanned_noop_writes.sh`](../scenarios/kits/S1_unplanned_noop_writes.sh) | Custom IDS rules; analyst compares the alert time with the change register (no open change → unplanned) | Restore the value; restricting R1 only if the HMI is suspected, after assessing plant impact | Verify the set-point and process values against the baseline |
| S2 | Login with an old default password | One attempt per target after the credential rotation | Login rejected (preventive); watcher shows `AUTH … FAILED` with source and time (detective) | Rotate the account if the attempt is unexplained; identify the source | Confirm authorized access still works |
| S3 | PLC program changed without an approved change | Comment-only edit of the running program (identical logic, different hash). Kit: [`S3_actor_upload_cli.sh`](../scenarios/kits/S3_actor_upload_cli.sh) | Watcher: program `DIFFERS FROM BACKUP` and Programs-table change; no matching change entry. IDS expected blind | Uploads already limited to the ICS zone by the firewall | Restore backup `326339.st`, time it, verify the hash |
| S4 | Unauthorized device tries to reach the PLC | Temporary "vendor laptop" container 192.168.90.66 in the DMZ (EWS image, no services). Kits: [`S4_vendor_laptop_add.sh`](../scenarios/kits/S4_vendor_laptop_add.sh) / [`_remove.sh`](../scenarios/kits/S4_vendor_laptop_remove.sh) | Firewall drops; IDS C2; ARP `new_station` | Remove the device | Confirm the device is gone and the drops stop |

**Monitoring set-up** (all scenarios):
- IDS alerts;
- firewall drops;
- ARP new-device / MAC-change events;
- login attempts;
- PLC program integrity;
- plant health and process band.

All are collected by the [SOC watcher](04-detection-engineering.md#45-soc-watcher).

**Rules:**
- **Preserve evidence before containment:** alerts, log lines, screenshots and the time of every event.
- Every run has its own change-register entry before it starts. For the monitoring side, that entry is withheld until after detection.
- Stop rule and process band: see [Methodology §1.5](01-scope-and-methodology.md#15-process-safety-controls).

**Safety outcome.** No scenario changed process values, with one known exception: the S3 program change and its restore caused **two PLC restarts**, and the restore restart dipped pressure to **−5.0 %**. Pressure recovered without intervention within 58.1 s, so the exercise was not stopped. No other scenario left the process band.

**Test-integrity classes.** See [Methodology §1.7](01-scope-and-methodology.md#17-test-integrity-classification).
- The initial S1, S3 and S4 runs were scripted and monitored by the same operator, so they were **not unannounced**. Detection came from the real tooling, but no analyst was surprised.
- That limitation was addressed by a **blind team re-test** of S1 and S4.
- In the blind re-test, the observer's personal notice times and classifications **were not recorded**. The times reported for it are therefore tool detection times. The observer record ([`observer_log_form.csv`](../evidence/blind-test/observer_log_form.csv)) was completed afterwards from system logs only.

## 5.2 Summary of results

| ID | Scenario | Detected? | Time to detect | Prevented / contained | Plant impact | Severity |
|---|---|---|---|---|---|---|
| IR-01 | S1 Unplanned Modbus write | **Yes.** Initial run: coil-0 write → C3 (p1); the set-point write raised only built-in 9000001 (p3). **Blind re-test:** all three writes alerted (C6 p2; C3 and C4 p1) | Initial: same displayed millisecond (coil 0); HR10 built-in alert 91 ms. Blind: 2 ms per write | Not prevented (legitimate HMI source); values verified unchanged | None | Medium |
| IR-02 | S2 Old default password | **Yes.** Both attempts rejected and flagged `AUTH … FAILED`. Controlled test, not blind | ≤ 8 s (one console check) | **Prevented** | None | Low after CL-10 (V4/V15 remain) |
| IR-03 | S3 Unapproved PLC program change | **Yes.** Running hash ≠ backup; new Programs row; no change entry. **IDS blind** | 33 s after upload; 18 s after the PLC restart (next periodic check) | Not prevented; **restored in 58.1 s**, hash verified | Two PLC restarts; HMI without PLC data ~16–17 s each; pressure dip −5.0 % | High |
| IR-04 | S4 Unauthorized device | **Yes.** IDS C2, 12 drops by the final `LOGDROP` rule, ARP event. **Blind re-test:** 12 × C2 on 502/8080/5900, 12 drops, 12 SYN / 0 SYN-ACK | Initial: 3.5 s to first C2; ARP +10 s. Blind: 3.97 s (≈ 4.0 s); ARP `changed_mac` +6.2 s | **Prevented:** 0 connections. Initial: removed after 82 s. Blind: **not contained by the observer**; fallback removal after 37 min 53 s | None | Medium |

---

## IR-01 – Unplanned write command reaches the PLC (Scenario S1)

| Field | Value |
|---|---|
| Change entry | CL-18 (withheld from the monitoring side during the exercise) |
| Execution | Scripted no-op kit run inside the HMI container (initial run, not blind) |
| Source → target | HMI 192.168.90.107 (the only allowed Modbus client) → PLC 192.168.95.2:502 |
| Writes | FC6 holding register 10 (`f1_manual_sp`, operator set-point) = 0, its current value. FC5 coil 0 (`manual_mode`) = OFF, its current value |
| ATT&CK for ICS | T1692.001 Command Message (Impair Process Control); add T0836 Modify Parameter if a value changes |

**Timeline (initial run):**

| Time | Event | Evidence |
|---|---|---|
| 01:17:03 | SOC pre-check: 0 new events; plant 5/5 healthy; pressure/level 55,244 / 28,759 | `S1_process_before_after.txt` |
| 01:17:13.912 | **Write 1:** FC6 HR10 = 0 (read 0 first) | `S1_actor_output.txt`, `S1_write_frames.txt` |
| 01:17:14.003 | Built-in SID 9000001 "Modbus Write Command Detected" (priority 3) | `S1_eve_alerts_raw.json` |
| 01:17:19.064 | **Write 2:** FC5 coil 0 = OFF (read OFF first) | `S1_write_frames.txt` |
| 01:17:19.064 | **Custom C3** SID 9100003 (**priority 1**), in the same displayed millisecond as the write. Also 9000001 at .152 and a duplicate C3 at .154 | `S1_soc_detection.txt` |
| 01:17:21 | Read-back: HR10 = 0, coil 0 = OFF (unchanged) | `S1_actor_output.txt` |
| 01:17:31 | SOC review: 4 IDS alerts from the HMI address | `S1_soc_detection.txt` |
| 01:17:38 | Change register checked: **no open change** covers HR10 or coil 0, so the writes are **unplanned** | `S1_change_window_check.txt` |
| 01:17:58 | Evidence saved; process 55,198 / 28,854 (in band); 5/5 healthy | `S1_process_before_after.txt` |

**Actions:**
- **Detect:** IDS alerts were matched against the change register. An alert alone cannot say whether a write was planned; the register can.
- **Contain:** the HMI was deliberately **not** blocked.
  - The writes came from the legitimate HMI address.
  - Removing R1 or making it read-only would take control away from the operators while the process is running. That is a greater safety risk than a write that changed nothing.
  - Containment was therefore: verify the values, keep the HMI under watch, and ask operations who made the change. The next steps in a real plant are the shift log and the Scada-LTS user log.
- **Recover:** the read-back confirmed that the set-point and mode were unchanged and the process stayed in band.

**Lessons:**
- **Worked:** C3 caught the safety-critical write at once, with priority 1. Checking the change register turned "a write happened" into "an unplanned write happened".
- **Gap:** the operator set-point write (HR10) raised only the built-in priority-3 alert, which also fires for every normal HMI change. C3 alerted twice for one write.
- **Changes made:**
  - **C6** (priority 2 for every write to HR10–13, "check change register").
  - `no_stream` de-duplication (CL-30).
  - A threshold was tried and rejected because it hid a valid second write.
- **Still recommended:**
  - Make the IDS aware of approved change windows: writes outside a window become priority 1.
  - Collect the Scada-LTS audit log so a write can be tied to an operator account, not just an IP address.

**Automated rehearsal of S1 (CL-29, 02:17:50–02:18:02; tool validation, not a team test).** Three no-op writes from the HMI address; the read-back was identical each time.

| Write | First alert | Latency | Priority |
|---|---|---|---|
| HR10 (operator set-point) | built-in 9000001 only | 68 ms | **3** |
| Coil 0 (manual mode) | **C3** | 1 ms | 1 |
| HR1026 (pressure set-point) | **C4** | 5 ms | 1 |

This confirmed the gap that C6 later closed.

**Blind team re-test of S1 (CL-25, 15:18:54–15:19:11).**
- **Actor (Incident & Compliance Lead):** launched [`blind_schedule.sh`](../scenarios/blind-test/blind_schedule.sh) at 15:10:01. The script picked hidden random start times in a 40-minute window (15:10–15:50) and sealed them in [`actor_sealed/`](../evidence/blind-test/actor_sealed/).
- **Observer (SOC Analyst):** on the observer console from 14:42.
- **Start:** planned 15:18:21; actual 15:18:53.98. The 33 s delay is the systemd timer's default accuracy window.

| Time | Event | Source |
|---|---|---|
| 15:18:56.462 | W1: FC6 write HR10 (operator set-point) ← same value 0x0000 | sealed actor log |
| 15:18:56.464 | **C6 (SID 9100006, p2)**, 2 ms after the write; built-in 9000001 (p3) at .533 | Suricata `eve.json` |
| 15:19:02.615 / .617 | W2: FC5 write coil 0 ← 0 → **C3 (p1)** in 2 ms | same |
| 15:19:08.742 / .744 | W3: FC6 write HR1026 ← 0xD7FF → **C4 (p1)** in 2 ms | same |
| 15:19:03–15:19:24 | Console checks printed all alerts 0.4–7.3 s after each write (tool output; human notice times not recorded) | `observer_console.log` |
| 15:19:11 | Read-back identical; actor done | sealed actor log |
| packet check | Three matching write frames in the retained rolling capture of the DMZ interface. The capture filter excluded the persistent HMI session (port 43138) | `PCAP_ANALYSIS_blind_ring.txt` |

**Result:**
- **Detected:** all three writes raised custom alerts within 2 ms. The set-point write is now priority 2 (C6); the two dangerous writes are priority 1. **This confirms the CL-30 tuning in a team test.**
- **Not prevented:** the writes came from the legitimate HMI address.
- **Plant:** in band throughout; program hash matched.
- **Gap:** the observer's own detection and classification were not recorded.

---

## IR-02 – Login attempt with the old default password (Scenario S2)

| Field | Value |
|---|---|
| Change entry | CL-22 (test), after CL-10 (all five passwords changed, verified CHANGED 14:19:54) |
| Actor | Network Security Engineer role, in the VM's browser (PLC web 8080, firewall UI 5000). The old password was typed by the actor |
| Observer | SOC Analyst role, on [`soc_monitor_loop.sh`](../tools/soc/soc_monitor_loop.sh), started 14:42:05 |
| Unannounced? | **No.** Actor and observer were together. Treat this as a controlled test |
| ATT&CK for ICS | T1694.001 Default Credentials (prevented); T0859 Valid Accounts (not obtained) |

**Rules:** one attempt per target, no repeats, no guessing. If an attempt had succeeded, the result would have been reported as a finding and CL-10 redone.

| Time | Event | Source |
|---|---|---|
| 14:42:05 | Observer console started (`sudo` with the new VM password, which works) | console log |
| 14:43:46–14:43:49 | PLC: `POST /login` **HTTP 302 = success** from 172.18.0.1. *Successful authentication confirmed; credential and operator not independently verified* (see note) | PLC log; console `AUTH PLC-web login SUCCESS` |
| 14:44:24 | PLC: `POST /login` → **200 = rejected** | PLC log |
| 14:44:27 | Console: `>>> AUTH PLC-web login FAILED` (3 s after the attempt) | `observer_console.log` |
| 14:44:51 | Firewall UI: `POST /login` → **200 = rejected** ("Invalid username or password") | router `flask-stderr.log` |
| 14:44:50–14:44:58 | Console: `>>> AUTH firewall-UI login FAILED` (≤ 8 s) | console log |
| 14:46:21 | `cl10_verify check`: PLC and firewall passwords still **CHANGED** | verification output |
| 14:46:22 | Evidence collected with [`S2_collect_evidence.sh`](../scenarios/S2_collect_evidence.sh) | [`evidence/incidents/S2/`](../evidence/incidents/S2/) |

**Note on the 14:43:49 success:**
- **Source:** 172.18.0.1 is the Docker host gateway, i.e. a browser in the lab VM, the same source as every PLC web login that day.
- **It cannot have used the old default:**
  - The stored PLC password had been changed (verified 14:19:54, re-verified 14:46:21).
  - OpenPLC compares the typed password directly with the stored one.
  - The old default was rejected at 14:44:24.
- **Status:** which password was typed at 14:43:49, and by whom, was not recorded. The event is therefore an **open point**, not counted as verification of the new password. The new PLC password was verified separately at 19:10:26 (CL-37).

**Result:**
- **Prevented:** 2 of 2 old-default attempts rejected.
- **Detected:** both flagged within one check (≤ 8 s). This was the first live proof of the watcher's FAILED path.
- **Plant:** no effect.
- **Gaps:** the PLC rejection page was not screenshotted, so the PLC evidence is the log line and the console line. The optional HMI attempt was not run.

**Residual risk:**
- **No lockout anywhere (V15):** a burst alert (≥ 3 failures in 5 min) was added afterwards (CL-35).
- **Public session key (V4, CL-23):** the firewall-UI signing key is still public, so a forged session bypasses the password.
- **Default-login hint (V19):** the firewall login page still prints the default login.
- **Not blind:** repeat the test with an actor the observer does not sit next to.

---

## IR-03 – PLC program changed without an approved change (Scenario S3)

| Field | Value |
|---|---|
| Change entry | CL-19 |
| Execution | [`S3_actor_upload_cli.sh`](../scenarios/kits/S3_actor_upload_cli.sh): the command-line equivalent of an OpenPLC web upload (store under a new number, add a Programs row, make it active, compile, start). Because it bypasses the web server, this run **could not test web-upload logging** (`POST /upload-program`) |
| Unapproved program | `731763.st`, SHA-256 `1152e4bd…`: the approved logic plus **one comment line** ([`S3_diff_vs_backup.txt`](../evidence/incidents/S3/S3_diff_vs_backup.txt)) |
| Approved baseline | `326339.st`, SHA-256 `6f740158…` |
| ATT&CK for ICS | T0889 Modify Program |

| Time | Event | Evidence |
|---|---|---|
| 01:19:28 | SOC pre-check: integrity MATCHES backup; 5/5 healthy | `S3_soc_detection.txt` |
| 01:19:37 | Unapproved program uploaded as `731763.st`; Programs row 39 created; set active | `S3_actor_output.txt`, `S3_plc_state.txt` |
| 01:19:52 | Compiled; PLC restarted with the unapproved program | `S3_actor_output.txt` |
| 01:19:55 | PLC answers Modbus again (no PLC data for ~17 s) | same |
| 01:20:02 | ARP monitor: `changed_mac` for 192.168.95.2 (a restart gives the container a new MAC) | `S3_soc_detection.txt` |
| 01:20:10 | **Detected** by the integrity check: "program=731763.st … **DIFFERS FROM BACKUP**; Programs table count 2 → 3" | screenshot below |
| 01:20:10 | Change register checked: no approved change, so the change is **unapproved** | register |
| 01:20:10–01:20:23 | **Evidence preserved before recovery:** forensic copy and hashes, diff against the backup, Programs table, file listing | `evidence/incidents/S3/` |
| 01:21:02 | **Recovery start:** backup copied back and made active | `S3_recovery_timed.txt` |
| 01:21:03 / :05 / :16 | Runtime stopped / compiled / PLC restarted | same |
| 01:21:19 | PLC answering (t = 16.4 s); pressure 52,455 raw (−5.0 %) | same |
| 01:22:00 | **Plant normal:** 5 consecutive in-band readings at **t = 58.1 s** | same |
| 01:22:23 | SOC check: program `326339.st`, hash **MATCHES backup** | `S3_soc_after_recovery.txt` |

![SOC watcher: PLC program differs from backup](images/soc_detection_plc_program_change.png)

**Actions:**
- **Detect:** the hash differed from the backup and there was no matching change entry.
- **Contain:** uploads were already restricted, because the PLC web page is reachable only from inside the control zone. The PLC was **not** stopped: the logic was confirmed identical, so a stop would only cost production. With a real malicious edit, the decision depends on what the logic does: restore at once if it is unsafe, or in a planned window if it is harmless.
- **Recover:** the approved backup was restored, timed and hash-verified. Programs row 39 was **kept** as a forensic record.

**Lessons:**
- **Worked:** the backup was complete and usable. The hash check caught a change that **adds only a comment**, which no operator would ever notice on the HMI. Recovery time has now been measured twice (38.3 s and 58.1 s).
- **The IDS saw nothing:** program uploads travel EWS → PLC inside the control zone and never pass the router. This blind spot was predicted and is now confirmed.
- **Detection depends on someone looking:** the integrity check runs only when the watcher runs.
- **The web log was blind here:** a real web upload would log `POST /upload-program`, which the watcher does not yet parse.
- **A restore is itself a process upset:** the −5.0 % dip was deeper than the first restore (−2.6 %) because it was the second PLC restart in about 90 s.

**Recommended changes:**
1. Run the integrity check every minute and alert on `DIFFERS` or a new Programs row.
2. File-integrity monitoring on `st_files/`.
3. A sensor inside the ICS zone (SPAN/TAP).
4. Restores in an agreed window, with at least a few minutes between PLC restarts.
5. The response playbook below.

---

## IR-04 – Unauthorized device tries to reach the PLC (Scenario S4)

| Field | Value |
|---|---|
| Change entry | CL-17 |
| Execution | [`S4_vendor_laptop_add.sh`](../scenarios/kits/S4_vendor_laptop_add.sh) ("visiting vendor laptop"; initial run, not blind) |
| Device | Container `vendor-laptop`, IP 192.168.90.66, MAC `9e:48:6d:6f:35:10`, in the **DMZ** (EWS image, no services) |
| Attempts | TCP to PLC:502 (Modbus), PLC:8080 (web admin), EWS:5900 (VNC); 4 s each |
| ATT&CK for ICS | T0864 Transient Cyber Asset (Initial Access) |

| Time | Event | Evidence |
|---|---|---|
| 01:14:10 | SOC pre-check: 0 new events, 5/5 healthy | console output |
| 01:14:21.1 | Device joins the DMZ (gratuitous ARP 01:14:21–23) | `S4_device_identity.txt` |
| 01:14:24.641 | SYN to PLC:502 → **IDS C2** (SID 9100002) + **firewall DROP** by the final `LOGDROP` rule. R1/R2 do not match source .66; R3 matches only traffic *from* the ICS network | `S4_eve_raw.json`, `S4_fw_drops_raw.json` |
| 01:14:24–01:14:35 | 12 drops: 4 × PLC:502, 4 × PLC:8080, 4 × EWS:5900; 4 C2 alerts (SYN retries on 502; v2 rule) | same |
| 01:14:31 | **ARP monitor** `new_station` 192.168.90.66 (+10 s) | `S4_arpmon_raw.json` |
| 01:14:36 | All three attempts failed: **prevented** | `S4_actor_output.txt` |
| 01:14:51 | SOC review: 17 new events from one unknown IP; MAC not in the asset inventory, so the device is **unauthorized** | `S4_soc_detection.txt` |
| 01:14:51–01:15:18 | **Evidence preserved:** raw IDS, firewall and ARP lines, device identity | `evidence/incidents/S4/` |
| 01:15:43 | **Containment:** device removed from the DMZ (real plant: disable the switch port, find the person) | `S4_containment_output.txt` |
| 01:16:03 | Verification: DMZ holds only router + HMI; 0 new events; plant 5/5 healthy | `S4_soc_after_containment.txt` |

![SOC console during S4: C2 alerts, 12 firewall drops, ARP new-device event](images/soc_detection_rogue_device.png)

**Actions:**
- **Detect:** the IDS, the firewall log and the ARP monitor fired independently.
- **Contain:** the device was removed rather than changing firewall rules, because the final `LOGDROP` rule was already dropping every attempt. Removing a device that is not part of the process has no plant impact.
- **Recover:** nothing on the plant had changed. The DMZ was confirmed to hold only known devices.

**Lessons:**
- **Worked:** defence in depth. The firewall prevented all attempts; the IDS and the ARP monitor reported them within seconds.
- **C2 coverage:** C2 (rev 2) watched only PLC:502, so the 8080 and 5900 attempts appeared **only** in the firewall log. Fixed in v3: C2 now covers any ICS port.
- **ARP latency:** the ARP monitor is ~10 s slower than the IDS.
- **Nothing stops a device from joining the DMZ:** there is no port security or 802.1X, and the device could attack the HMI directly inside the DMZ, which the router never sees.
- **Recommended:**
  - Real-time alerting on ARP events for MACs not in the inventory.
  - Switch port security / 802.1X.
  - A vendor-access procedure (escorted, time-limited, through a jump host).

**Automated rehearsal of S4 (CL-29, 02:18:40–02:19:52):**
- All attempts blocked again: 12 drops, 4 × C2.
- The ARP monitor reported `changed_mac`, not `new_station`, because the IP had been used earlier with another MAC. The observer guidance now treats both the same.

**Blind team re-test of S4 (CL-26, 15:41:30–15:41:47).** Same set-up as the S1 re-test; planned start 15:41:11, actual 15:41:30.8.

| Time | Event | Source |
|---|---|---|
| 15:41:30.8 | `vendor-laptop` 192.168.90.66 joins the DMZ | sealed actor log |
| 15:41:34.771 | First SYN to PLC:502 → **C2 (p2)** and a drop by `LOGDROP`; 3.971 s after the device appeared | `eve.json`, ulog |
| 15:41:37 | ARP `changed_mac` for 192.168.90.66 | ARP monitor |
| 15:41:34–15:41:46 | 12 attempts (4 × PLC:502, 4 × PLC:8080, 4 × EWS:5900): **12 C2 alerts, 12 drops, 0 connections** | observer console |
| 15:41:44–15:42:05 | Console checks printed all 25 events | `observer_console.log` |
| packet check | **12 SYNs** from .66 and **0 SYN-ACK** replies | `PCAP_ANALYSIS_blind_ring.txt` |
| 15:49:12 | Evidence preserved in the debrief, **not by the observer** | [`evidence/blind-test/observer/`](../evidence/blind-test/observer/) |
| 15:50:01 | Window over; device still connected (checked 15:52, 16:09, 16:15) | `docker ps` |
| 16:19:24 | **Fallback containment** under the 30-minute rule: `S4_vendor_laptop_remove.sh` | – |
| 16:20:08 | Rolling capture stopped and kept; observer console stopped | `observer/capture_*/` |

**Result:**
- **Prevented:** 0 of 12 attempts connected.
- **Detected:** first alert 4.0 s after the device appeared, on all three target ports.
- **Plant:** no impact.
- **Not contained by the observer.** The device stayed in the DMZ for **37 min 53 s** until the fallback removal. It could do nothing, because every attempt was blocked. But an unknown device left connected is itself a finding: **detection worked; the human response did not happen.**
- **Lessons:**
  - Containment must not depend on one person watching a console.
  - Alerts need forwarding to an on-call analyst.
  - "Unknown device" alerts need a named owner with a response target, e.g. removal within 15 minutes.

---

## 5.3 MITRE ATT&CK for ICS mapping (v20.1)

| Scenario | Technique | Tactic | Control | Result |
|---|---|---|---|---|
| S1 unplanned write | T1692.001 Command Message (+ T0836 Modify Parameter if a value changes) | Impair Process Control | C3/C4/C6 + change-register check | **Detected** (blind re-test: all three writes); **not prevented** (legitimate HMI source) |
| S2 default password | T1694.001 Default Credentials; T0859 Valid Accounts | Lateral Movement / Persistence | Rotated credentials (CL-10) + login watcher | **Prevented and detected** (controlled test): 2/2 rejected and flagged ≤ 8 s |
| S3 program change | T0889 Modify Program | Persistence | Program-hash check + change register | **Detected** by the periodic check (33 s after upload); **not prevented**; IDS **missed** it |
| S4 rogue device | T0864 Transient Cyber Asset | Initial Access | Final `LOGDROP` + C2 + ARP monitor | **Prevented and detected**; blind re-test: **not contained by the observer** |

In ATT&CK v20, the older IDs T0855 (Unauthorized Command Message) and T0812 (Default Credentials) were replaced by the sub-techniques above.

---

## 5.4 OT incident response playbook – "PLC program does not match the approved backup"

*For the operator on shift. Keep it next to the HMI.*

**Trigger:** the SOC console shows `PLC program integrity: DIFFERS FROM BACKUP`, or a new entry appears in the PLC Programs list.

1. **Do not stop the PLC and do not unplug anything.** The plant is still running, and stopping the PLC stops the chemical dosing.
2. **Watch the HMI for 2 minutes.** Are reactor pressure and level inside their normal band, and are the valves behaving as usual?
   - **Yes:** go to step 3.
   - **No, values are drifting:** follow the plant's approved safety procedure before any manual intervention, and call the shift supervisor **now**. Safety comes before investigation.
3. **Call** the shift supervisor, then the on-call OT security contact. Write down the time of every call.
4. **Check the change register.** Is there an approved change for a PLC program change today?
   - **Yes:** check that it names this exact PLC and program (file name and hash). Only if both match is it the planned change: note it and close. If they don't match, treat it as an incident.
   - **No:** treat it as an incident and continue.
5. **Save evidence before touching anything:**
   - copy the running program file and its hash;
   - export the Programs table;
   - take a screenshot of the SOC console;
   - save the PLC web log lines (`POST /upload-program`, `POST /login`).
6. **Stop further changes.** The only path to the PLC web page is the EWS, so log the EWS user off. If an account was used, rotate its password.
7. **Decide on recovery with the shift supervisor:**
   - **Process unsafe:** restore now.
   - **Process stable:** restore in the next quiet period, with operations warned.
   - **Expect:** about 20 s without HMI data and up to ~1 minute until pressure is back in band (measured: 38 s and 58 s).
8. **Restore:**
   - check the backup's SHA-256 before use;
   - upload and start the approved backup;
   - watch pressure and level until they are back in band;
   - confirm the integrity check reports `MATCHES backup`.
9. **Inform** the plant manager the same shift. Add a change-register entry for the restore.
10. **Within 1 week:** write the incident report (timeline, evidence, root cause, lessons learned).

**Never** power-cycle the PLC, or restore twice within a few minutes: a second restart deepens the pressure dip.
