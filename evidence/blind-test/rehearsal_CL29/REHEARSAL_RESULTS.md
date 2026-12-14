# CL-29 – Automated tool rehearsal of the blind S1/S4 re-test (18 Nov 2026, 02:17–02:24)

> **Automated rehearsal, not a team-observed test.**
> - The actor kits and the observer console were run end to end by automation.
> - The purpose was to prove that the tooling works before the blind team test, in which an Incident and Compliance Lead acted and a SOC Analyst observed.
> - These numbers measure the **tools**, not human detection.

## Measured (sealed actor logs, Suricata `eve.json` timestamps, observer console)

| Step | Actor time | First tool alert | Latency | Priority | Shown on the observer console |
|---|---|---|---|---|---|
| S1 W1 FC6 HR10 = same value (operator set-point) | 02:17:50.059 | built-in 9000001 at 02:17:50.127 | 68 ms | **3 only** (no custom rule) | 02:18:11 |
| S1 W2 FC5 coil 0 = same value (manual mode) | 02:17:56.202 | **C3** 9100003 at 02:17:56.203 | 1 ms | 1 | 02:18:11 |
| S1 W3 FC6 HR1026 = same value (`pressure_sp`) | 02:18:02.506 | **C4** 9100004 at 02:18:02.511 | 5 ms | 1 | 02:18:11 / 02:18:29 |
| S4 kit started (device 192.168.90.66) | 02:18:39.948 | **C2** 9100002 + FW DROP at 02:18:44.369 | 4.4 s after start (container start + 3 s wait) | 2 | 02:19:08 |
| S4 three attempts | 502, 8080, 5900: all "no connection" | 12 FW DROPs 02:18:44–02:18:55 | – | – | 02:19:08 |
| S4 ARP | – | `changed_mac` 192.168.90.66 at 02:18:44 (the IP had been used earlier with another MAC) | ~0 s | – | 02:19:08 |
| Evidence preserved | – | `preserve_evidence.sh REH1` at 02:19:49 | – | – | – |
| Containment | – | Device removed at 02:19:52; the following checks showed 0 new events | – | – | 02:20:03–02:20:22 |

**What the numbers show:**
- The read-back after the writes was identical (HR10 = 0, coil 0 = OFF, HR1026 = 0xD7FF = 55295).
- Process at 02:20:50: pressure 55,180 and level 28,760 raw, inside the band. All 5 containers healthy. PLC program hash matches the backup.
- The IDS reacts in milliseconds. What an analyst sees depends on how often the console checks, here 21–24 s.
- Gap confirmed again: an operator set-point write (HR10) from the HMI gets only the low-priority built-in alert. Closed later by C6 (CL-30).

## Defects found and fixed (re-tested)

1. **The rolling packet capture never ran.** `pgrep -f 'tcpdump.*blind_ring'` matched its own command line, so the script believed a capture was already running. Fixed with the pattern `[t]cpdump.*blind_ring` and a detached start (`docker exec -d`). Re-tested 02:23: capture running, file collected.
2. **The observer label defaulted to the SOC Analyst role,** so a rehearsal could be mislabelled as a team observation. The console log of this rehearsal shows that default label. The default is now `UNSET`, and the observer must set `OBSERVER=…` explicitly.
3. **The console checked only every ~19 s.** Shortened to about 13 s.
4. **The ARP monitor reports `changed_mac` (not `new_station`) for a device re-using an IP.** The observer guidance now treats both the same.

**Folder contents:**
- the sealed actor logs;
- the evidence folder `evidence_REH1_*`;
- the observer console logs;
- the checksum lists of the capture folders from the fix tests (captures not published).
