# Evidence

Raw evidence captured during the assessment (17–18 Nov 2026) and the later maintenance work (December 2026). Which file supports which claim: [Appendix D – Evidence index](../docs/10-evidence-index.md).

| Folder | Content |
|---|---|
| `workstreams/` | Text evidence per workstream: T1 build, T2 discovery, T3 hardening, T4 detection and recovery, T6 final verification |
| `asset-discovery/` | Host sweeps and per-host port scans (nmap output) |
| `modbus-baseline/` | Modbus statistics before and after the firewall change |
| `network-hardening/` | Firewall drop summary; 5-minute process-stability comparison |
| `plc-backup/` | Checksums and metadata of the approved PLC program backup |
| `ids-tests/` | Offline replay results (v2, v3), live test alerts, deployed rule files |
| `soc/` | SOC watcher timeline during the assessment |
| `incidents/S1`–`S4` | Initial exercise runs: actor output, raw alerts, firewall/ARP lines, timed recovery |
| `blind-test/` | Sealed actor logs, observer console, debrief evidence, capture analysis, observer record, automated rehearsal (CL-29) |

## Preparation for publication (redaction log)

This is a **sanitised copy**. The original records are kept unchanged in a private archive. Only the following systematic edits were made; nothing else in the technical content (values, timestamps, alerts, addresses, hashes of plant artefacts) was altered.

| # | Edit | Scope |
|---|---|---|
| 1 | Personal names replaced by role titles (Network Security Engineer, SOC Analyst, Incident and Compliance Lead); personal ID numbers and the organisation name removed | All files |
| 2 | **Project code replaced by `OTLAB`**, including in IDS rule messages (`msg:"OTLAB C2 …"`), alert and console logs, service names and the shared-folder path (`/media/sf_otlab`). In the two published screenshots that showed it, the original code is covered by grey boxes | Rules, logs, scripts, 2 images |
| 3 | Internal work-package labels (e.g. "Task 3.5") removed or replaced by workstream names | Evidence annotations, scripts |
| 4 | Password hashes replaced by `[REDACTED password hash]`. Vendor default credentials were already redacted at capture time (`[vendor default - redacted]`). No credential was ever recorded | Firewall configuration snapshots, inspection output |
| 5 | Annotation lines that named who executed a step, or referred to project communications, were neutralised (for example, "Reading (19:18; …)"). Roles are kept where the human role matters to the result: actor, observer, authorized team member entering a credential | A few analyst-annotation lines |
| 6 | File paths updated to this repository's layout | Scripts, evidence references |
| 7 | Screenshot metadata removed by re-encoding | `docs/images/` |

## Integrity notes

- [`SHA256SUMS`](SHA256SUMS) lists the SHA-256 of every **published** file under `evidence/`. Verify with `sha256sum -c SHA256SUMS` from this folder.
- Files named `SHA256SUMS.capture` are the checksum lists written **at capture time**. They refer to the original, unredacted files, some of which are not published (packet captures, screenshots). Redacted files will not match them. They are kept to document the chain of custody of the private archive.
- The SHA-256 of the deployed v3 rule file quoted in the documentation (`409acd63…`) refers to the deployed file, before edit 2.

## Not published

The following stay in the private archive:
- **Packet captures:** the statistics and analyses derived from them are published.
- **PLC program files** (`.st`): they derive from the GRFICSv3 program.
- **Most screenshots**.
