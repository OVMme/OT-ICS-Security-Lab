# 1. Scope and Methodology

## 1.1 Objective

Assess and harden the OT network of a water-treatment process unit **without stopping it**, then prove the result. The work had six parts:

1. Inventory every asset and its normal Modbus behaviour.
2. Find and rank the weak points.
3. Implement least-privilege network controls and remove default credentials.
4. Build plant-specific detection and measure it.
5. Run four incident scenarios end to end: detect, contain, recover, learn.
6. Assess the result against the Saudi NCA **Operational Technology Cybersecurity Controls (OTCC-1:2022)** at criticality level **L1 (High)**.

## 1.2 System under assessment

| Item | Value |
|---|---|
| Plant | *GC Desalination Plant – Chemical Treatment Unit* (fictional). The unit doses the chemicals that make the water safe |
| Process model | [GRFICSv3](https://github.com/Fortiphyd/GRFICSv3) chemical-reactor simulation (Fortiphyd Logic) |
| Criticality | OTCC facility level L1 (High): all 151 OTCC controls and sub-controls apply |
| Host | Windows host → VirtualBox VM `GRFICS-Lab` (Ubuntu 24.04.5, 4 vCPU, 8 GB RAM, 60 GB) → Docker |
| Containers | `simulation` (physics + six field I/O Modbus servers), `plc` (OpenPLC), `HMI` (Scada-LTS), `EWS` (engineering workstation), `router` (iptables firewall + web UI, Suricata 7.0.10, dnsmasq, ARP monitor) |
| Assessment window | 17–18 Nov 2026 (lab state frozen 18 Nov 19:29); documentation reviewed December 2026 |

**Out of scope:**
- the Docker admin bridge `172.18.0.0/16`, which is lab plumbing that bypasses the router;
- the optional attacker-tooling containers shipped with GRFICSv3 (Kali, Caldera), which were never started;
- the Windows host.

## 1.3 Roles

The work was organised into three functional roles.

| Role | Area of responsibility |
|---|---|
| Network Security Engineer | Lab build, discovery, firewall design, change control |
| SOC Analyst | IDS rules, monitoring, blind-spot analysis, observer role in exercises |
| Incident & Compliance Lead | Incident scenarios, backup and recovery, OTCC assessment, actor role in exercises |

A large part of the lab execution was scripted. The documentation therefore describes *what was done and what was observed*, not who typed each command. Where a result depends on a person (credential entry, the observer's response in the blind test), the role is named.

## 1.4 Rules of engagement

- Scan and test **only the lab**.
- Use low-rate, one-host-at-a-time probing (≤ 10 packets/s, 5 s between hosts). Send no version probes to the PLC.
- Take a snapshot or configuration backup before every significant change.
- **Write every change into the change register** ([Appendix B](08-change-register.md)).
- Never fabricate evidence. Never show credentials in screenshots, logs or reports.
- Stop and roll back if the process drifts.

## 1.5 Process safety controls

| Control | Definition |
|---|---|
| **Process band** | From 1 % below the minimum to 1 % above the maximum of the 5-minute baseline (n = 150 readings). Raw reactor pressure 54,573–55,939; level 28,468–29,213. That is about ±1.2 % (pressure) and ±1.3 % (level) around the midpoints. Conversion: pressure = raw / 65535 × 3200 kPa; level = raw / 65535 × 100 % |
| **Stop rule** | Stop and roll back if pressure or level leaves the band, if HMI values freeze for more than 10 s, or if a container becomes unhealthy. *Refinement adopted after the exercises:* stop only if a value stays out of band for 5 consecutive readings, unless an approved restart explains it |
| **No-op writes** | Every test write first read the current value and wrote the **same** value back; read-back confirmed no change. A defect in the first test script made it abort all writes, which proved the fail-safe |
| **Rollback points** | VirtualBox snapshots `baseline`, `pre-task3`, `pre-plc-restore`, `pre-cl10` and a final snapshot; a PLC program backup with SHA-256; firewall configuration saved before every edit |

## 1.6 Workstreams and evidence IDs

Evidence files carry the prefix of the workstream that produced them. The full list is in [Appendix D](10-evidence-index.md).

| ID | Workstream | Main document |
|---|---|---|
| T1 | Lab build and plant baseline | [Lab setup](../lab/README.md) |
| T2 | Asset discovery, Modbus baseline, weak points | [Appendix A](02-asset-inventory.md) |
| T3 | Network hardening and verification | [Network hardening](03-network-hardening.md) |
| T4 | Detection engineering and recovery timing | [Detection engineering](04-detection-engineering.md) |
| T5 | Incident scenarios S1–S4 | [Incident response](05-incident-response.md) |
| T6 | Final verification and credential checks | [Network hardening §3.6](03-network-hardening.md#36-credential-rotation-and-verification) |

## 1.7 Test-integrity classification

Every exercise result is labelled with how it was run. Detection by tooling and detection by a person are reported separately.

| Class | Meaning | Used for |
|---|---|---|
| **Initial run** | Scripted scenario kit; the same operator ran the scenario and the monitoring, so it was **not unannounced** | S1, S3, S4 on 18 Nov 01:14–01:22 |
| **Automated rehearsal** | Tool validation only; never reported as team detection | CL-29, CL-41–CL-43 |
| **Blind team re-test** | Start times hidden by a random scheduler. An actor role and an observer role took part; the observer was not told when anything would start | S1 and S4, 18 Nov 15:10–15:50 (CL-25/26) |
| **Controlled test** | Actor and observer present together; not blind | S2, 18 Nov 14:43–14:46 |

## 1.8 Credential handling

- No credential appears anywhere in this repository, in evidence or in screenshots.
- Authorized team members entered new passwords at the console. They were never written down.
- Password changes were verified with **keyed fingerprints**, never by reading a password: [`tools/cl10_verify.sh`](../tools/cl10_verify.sh) HMACs each stored credential field with a random root-only key and prints only `CHANGED`/`UNCHANGED`.
- A screenshot of the firewall login page was deleted because that page prints the vendor default login (finding V19). In one other preserved screenshot the hint was blacked out.

## 1.9 Conventions

- **Times:** local time, Asia/Riyadh (UTC+3). Router and container logs are in UTC and were converted (+3 h).
- **Detection latency:** measured on one clock (Suricata packet time vs. alert time). Console latency (the time an alert appears on the analyst console) is reported separately.
- **Raw values:** pressure and level are given as raw 16-bit register values unless stated in kPa or %.
