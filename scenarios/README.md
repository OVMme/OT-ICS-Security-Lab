# Exercise Scenarios

> ⚠️ Isolated lab only. See [SECURITY.md](../SECURITY.md).

Results and timelines: [Incident response](../docs/05-incident-response.md).

## Scenario kits (`kits/`)

| Kit | Scenario | Effect on the plant |
|---|---|---|
| `S1_unplanned_noop_writes.sh` | S1: unplanned Modbus writes (HR10 operator set-point, coil 0 manual mode) from the HMI address | **No-op.** Each value is read first and written back unchanged; aborts if a read fails |
| `S1_blind_noop_writes.sh` | S1 for the blind re-test: adds HR1026 (`pressure_sp`) | No-op, as above |
| `S3_actor_upload_cli.sh` | S3: command-line equivalent of an OpenPLC web upload (new program file, Programs row, active program, compile, start) | **Restarts the PLC runtime** (~16–17 s without PLC data). Needs `S3_chemical_unapproved_edit.st` next to it: a copy of the running GRFICSv3 program plus one comment line (not distributed; see [NOTICE](../NOTICE.md)) |
| `S4_vendor_laptop_add.sh` / `S4_vendor_laptop_remove.sh` | S4: temporary "vendor laptop" container (192.168.90.66) in the DMZ trying PLC:502, PLC:8080 and EWS:5900 | None: the device only attempts connections |

## Blind re-test tooling (`blind-test/`)

| Script | Role | Purpose |
|---|---|---|
| `blind_schedule.sh` | Actor | Picks **hidden random start times** for S1 and S4 inside an agreed window (≥ 30 min) using transient systemd timers. Times are sealed in `evidence/blind-test/actor_sealed/` until the debrief |
| `blind_S1_actor.sh`, `blind_S4_actor.sh` | Actor | Run the kits and write sealed actor logs |
| `preserve_evidence.sh` | Observer | Saves IDS, firewall, ARP, login and PLC-state evidence with SHA-256 sums **before** containment |
| `observer_end.sh` | Observer | Stops the rolling capture and keeps the files |
| (`../tools/soc/soc_monitor_loop.sh`) | Observer | Observer console |

**Rules of the blind test:**
- Only the window is agreed. The observer does not know which scenario comes when, or how many.
- The stop rule applies throughout (process band, HMI freeze > 10 s, unhealthy container).
- Fallback: if the observer has not contained a test device 30 minutes after the window ends, it is removed and the miss is recorded.
- If the arrangement cannot be met, the run is **not** reported as blind.

## S2 evidence collection

[`S2_collect_evidence.sh`](S2_collect_evidence.sh) saves the PLC and router login log lines and the watcher output after the default-password test.
