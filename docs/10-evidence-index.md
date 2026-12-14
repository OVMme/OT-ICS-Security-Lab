# Appendix D – Evidence Index

Every quantitative claim in this documentation traces to a file under [`evidence/`](../evidence/). For how the evidence was sanitised for publication (redaction log, integrity notes), see [`evidence/README.md`](../evidence/README.md). Checksums of the published files are in [`evidence/SHA256SUMS`](../evidence/SHA256SUMS).

## D.1 Lab build and baseline (T1, T2)

| Evidence | Supports |
|---|---|
| `workstreams/T1_06_modbus_liveness_router_tcpdump.txt` | Plant running; HMI ↔ PLC Modbus present after build |
| `workstreams/T2_00a_cl05_attempt1_failed.txt`, `T2_00b_cl05_tools_installed.txt` | Tool installation (CL-05), including the failed first attempt |
| `workstreams/T2_01_discovery_portscan_from_EWS.txt`, `asset-discovery/*` | Host discovery and port scan ([Appendix A.2–A.3](02-asset-inventory.md)) |
| `workstreams/T2_02_modbus_tshark_analysis.txt`, `modbus-baseline/T2_modbus_baseline_stats.md` | Modbus baseline ([A.4](02-asset-inventory.md#a4-normal-modbus-behaviour-baseline)) |
| `workstreams/T2_03_weakpoint_readonly_checks.txt` | Weak points V1–V11 (read-only configuration inspection) |

## D.2 Network hardening (T3)

| Evidence | Supports |
|---|---|
| `workstreams/T3_01_before_firewall_reachability.txt` | Reachability before the change |
| `workstreams/T3_02_CL07_R1R2.txt`, `T3_03_CL08_remove_allow_all.txt`, `T3_04_CL09_R3_final_reachability.txt` | Each firewall step and its verification |
| `workstreams/T3_05_post_change_stability_5min.txt`, `network-hardening/T3_process_stability_compare.txt`, `modbus-baseline/T3_modbus_after_firewall_stats.md` | No process impact; same HMI session survived |
| `network-hardening/fw_drop_summary.txt` | Blocked probes logged as `FW DROP` |
| `../config/firewall/history/*.json` | Firewall configuration before and after each step (password hash redacted) |
| `workstreams/T3_08_PLC_program_hash_vs_backup.txt`, `plc-backup/*` | Running program = backup (SHA-256) |
| `docs/images/firewall_rules.png` | Rules R1–R3 in the firewall UI |

## D.3 Detection engineering and recovery (T4)

| Evidence | Supports |
|---|---|
| `workstreams/T4_01_CL12_load_custom_rules.txt` | v2 rules loaded live (CL-12) |
| `workstreams/T4_02_suricata_parse_errors_since_boot.txt` | ~30 built-in rules never load |
| `workstreams/T4_03a_CL13_aborted_parser_bug.txt` | Fail-safe aborted all writes on a parser defect |
| `workstreams/T4_03b_CL13_live_test_alerts.txt`, `ids-tests/live/CL13_live_alerts.txt` | Live v2 test: C3 2 ms, C4 1 ms |
| `ids-tests/offline_v2/*` | Offline tests T1–T6 (v2) |
| `ids-tests/offline_v3/*` | v3 replay: baseline, PLC restart, S1, S4, synthetic T1–T6; `variant_no_stream.rules` |
| `ids-tests/live/CL30_live_verification_alerts.txt`, `ids-tests/live/local.rules.*` | v3 live verification; deployed rule files before and after |
| `workstreams/T4_04_plc_restore_recovery_time.txt` | Recovery time 38.3 s |
| `soc/soc_live.log` | Watcher timeline during the assessment |
| `docs/images/ids_custom_rules_alerts.png` | Custom rules loaded and live alerts |

## D.4 Incident exercises (T5)

| Evidence | Supports |
|---|---|
| `incidents/S1/*` | IR-01 initial run: write frames, raw alerts, change-register check, process before/after |
| `incidents/S2/*` | IR-02: PLC and router login log lines, console output |
| `incidents/S3/*` | IR-03: actor output, PLC state, diff against the backup, timed recovery, post-recovery check |
| `incidents/S4/*` | IR-04: device identity, raw IDS/firewall/ARP lines, containment and verification |
| `blind-test/actor_sealed/*` | Hidden schedule and actor logs of the blind re-test |
| `blind-test/observer/observer_console.log` | Observer console output (tool detection times) |
| `blind-test/observer/evidence_BLIND_S1S4_debrief_*/` | Evidence preserved at the debrief |
| `blind-test/observer/capture_*/PCAP_ANALYSIS_blind_ring.txt` | Packet-level confirmation: 3 write frames (S1); 12 SYN / 0 SYN-ACK (S4) |
| `blind-test/observer_log_form.csv` | Observer record, completed from system logs (no personal observer record) |
| `blind-test/rehearsal_CL29/*` | Automated tool rehearsal and the defects it found |
| `docs/images/soc_detection_rogue_device.png`, `soc_detection_plc_program_change.png` | Console views during S4 and S3 |

## D.5 Final verification (T6)

| Evidence | Supports |
|---|---|
| `workstreams/T6_04_CL24_EWS_VNC_auth_verification.txt` | VNC offers only password authentication |
| `workstreams/T6_05_final_system_health.txt`, `T6_07_final_verification_20261118_1814.txt` | Final state of plant and controls; temporary controls removed |
| `workstreams/T6_09_*` to `T6_13_*` | New credentials verified by logins (results only; no credential recorded) |
| `docs/images/hmi_live_values.png`, `plant_3d_view.png` | Plant and HMI in normal operation after recovery |

## D.6 Not published

The following evidence exists in the private project archive and is not part of this repository:
- **Packet captures (`.pcap`):** they contain full lab traffic. Statistics and analyses derived from them are published.
- **The PLC program, its unapproved variant and the forensic copy (`.st`):** these derive from the GRFICSv3 PLC program and contain no findings beyond the published hashes and diff.
- **Most screenshots:** a selection is published under [`docs/images/`](images/).
- **Login-page screenshots:** never retained if they showed default credentials (V19).
