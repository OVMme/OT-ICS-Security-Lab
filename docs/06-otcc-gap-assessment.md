# Appendix C – NCA OTCC-1:2022 Compliance Gap Assessment

| Item | Value |
|---|---|
| Scope | GC Desalination Plant – Chemical Treatment Unit (GRFICSv3 lab) |
| Facility level | **L1 (High)**. At L1 all 151 OTCC controls and sub-controls apply (L1 includes L2 and L3), so none of the selected controls is "not applicable" |
| Basis | Lab status as of 18 Nov 2026 19:29; reviewed December 2026 |
| Source | NCA *Operational Technology Cybersecurity Controls (OTCC-1:2022)*, official English PDF. Control wording is **paraphrased**; control numbers are quoted from the document and were re-checked against it |
| Status values | Implemented · Partially Implemented · Not Implemented · Not Applicable |

**Overall at L1: 0 Implemented · 8 Partially Implemented · 0 Not Implemented.**
The largest open identity risk is the firewall manager's public session-signing key (V4, CL-23).

## C.1 Gap assessment

| OTCC subdomain | Why it applies | Controls assessed | Status | Evidence | Assessment at L1 |
|---|---|---|---|---|---|
| **2-4 Networks Security Management** | Firewall between DMZ and process zone allowed everything (V1); HMI in the DMZ (V6) | 2-4-1-1, 2-4-1-2, 2-4-1-6, 2-4-1-9, 2-4-1-13, 2-4-1-14, 2-4-1-16 | **Partially Implemented** | Before/after reachability (T3_01, T3_04); rules (T3_02, T3_03); drop log; 5-minute stability (T3_05); CL-07 to CL-09. **IR-04:** rogue DMZ device blocked on PLC:502, PLC:8080 and EWS:5900 (12 drops, 0 connections) | L1 requires strict segmentation through controlled choke points. **Done:** zones, default deny, only HMI→PLC:502 and EWS→HMI:8080 cross, proven under test. **Gaps:** HMI at the wrong Purdue level; no jump host for vendor/engineering access; firewall UI reachable from every zone; no port security in the DMZ |
| **2-2 Identity and Access Management** | Default passwords on PLC, HMI, firewall UI and EWS (V4, V5); EWS VNC without password (V3); scenario S2 | 2-2-1-3, 2-2-1-4, 2-2-1-7, 2-2-1-8, 2-2-1-9, 2-2-1-11 | **Partially Implemented** (was Not Implemented until 18 Nov 14:19) | CL-10 (all five accounts CHANGED, 14:19:54), CL-24 (VNC asks for a password, 15:07), CL-37 (all new passwords confirmed by logins); IR-02 (old passwords rejected, detected ≤ 8 s); V12, V15, V19 | Verdict per sub-control:<br>- **2-2-1-3** (default credentials changed): **Met** for every in-scope account.<br>- **2-2-1-4** (session authenticity, session lockout, timeout): **Not met.** The firewall manager's session key is the public default (V4, open). Session timeouts were not tested. *Login* lockout (V15) is a separate weakness.<br>- **2-2-1-7** (remote access: risk-assessed, MFA, encrypted, time-limited, monitored): **Partial.** VNC now needs a password, but there is no MFA, no encryption, no time limit and no recording; 8-character VNC limit; setting lost on container re-creation.<br>- **2-2-1-8** (password standards): **Partial.** The 14+ character rule is procedural; the firewall UI accepts 6 characters (V16).<br>- **2-2-1-9** (secure password storage): **Not met.** The PLC stores its password in plain text (V12).<br>- **2-2-1-11** (immediate revocation): **Not evidenced.** Shared accounts; no individual users or revocation process.<br>- **Other gaps:** the firewall login page still prints the old default (V19); only a burst alert exists for failed logins (CL-35) |
| **2-3 System and Processing Facilities Protection** | PLC, HMI and EWS run unneeded services and default configurations | 2-3-1-2, 2-3-1-4, 2-3-1-7, 2-3-1-11, 2-3-1-12 | **Partially Implemented** | PLC protocol settings (T2_03, T3_09); port scan (T2_01); integrity check (IR-03); IDS C2 live (IR-04) | PLC least functionality confirmed. Program-integrity checking detected the IR-03 change. **Gaps:** EWS only partly hardened (VNC password added, lost on rebuild; full sudo remains, V3); router UI uses the public session key; the integrity check runs on demand, not continuously |
| **2-11 Cybersecurity Event Logs and Monitoring Management** | Security events were not monitored; IDS blind spots | 2-11-1-1, 2-11-1-3, 2-11-1-5, 2-11-1-7, 2-11-1-8, 2-11-1-10 | **Partially Implemented** | 7 custom signatures (C1–C6, C5b) with per-SID tests: offline 6/6, live 3/3. **IR-01:** C3 in the same displayed millisecond as the write. **IR-04:** C2 in 3.5 s, ARP in 10 s. **IR-03:** IDS blind, caught only by the hash check | **2-11-1-10** (boundary monitoring) and **2-11-1-8** (new-device alerts) work, tested live. **2-11-1-7:** malicious writes to coil 0/40 and HR ≥ 1024 detected (priority 1); operator set-point writes raise priority 2 (C6); C2 covers every port into the ICS zone. **2-11-1-5** (upload detection): only by the periodic hash; the IDS cannot see uploads. **Gaps:** no continuous review (2-11-1-3); no SIEM; no centralized EWS authentication logs; ~30 built-in IDS rules fail to load; no sensor inside the ICS zone |
| **2-8 Backup and Recovery Management** | The PLC program must be recoverable after an incident | 2-8-1-1, 2-8-1-2, 2-8-1-4 | **Partially Implemented** | PLC backup + SHA256SUMS; firewall configuration backups; VM snapshots; restore **38.3 s** (T4_04) and **58.1 s** (IR-03), hash verified | **2-8-1-2:** engineering and configuration files included; restore **tested twice** with measured recovery times. **Gaps:** backups are not in a central offline store (2-8-1-1) and are protected only by hash, not by access control (2-8-1-4). OpenPLC has no program download, so the backup is verified by hash (T3_08) |
| **2-12 Cybersecurity Incident and Threat Management** | Four incident scenarios must be detected, contained, recovered and learned from | 2-12-1-2, 2-12-1-3, 2-12-1-5, 2-12-1-7 | **Partially Implemented** | IR-01 to IR-04 with timelines, evidence, root cause and lessons; blind team re-test of S1/S4 (hidden schedule, observer console, preserved evidence); S2; S3 playbook | **2-12-1-7** (periodic exercises): all four scenarios run; S1/S4 repeated blind. **2-12-1-2:** reports include root cause and lessons. **2-12-1-3:** a response sequence exists and was used. **2-12-1-5** (OT recovery in IR/BCP): **partly evidenced.** The restore was drilled twice but is not integrated with IT recovery or a BCP. **Gaps:** the blind-test observer's notice times and classification were not recorded; evidence preservation happened in the debrief, not by the observer; the observer did not contain the S4 device; S2 was controlled, not blind; no communications plan (2-12-1-4); no link to IT IR or the BCP (2-12-1-1) |
| **1-5 Cybersecurity in Change Management** | Every change must be approved and registered first; S3 is an unapproved change | 1-5-1, 1-5-2, 1-5-3-2, 1-5-3-5 | **Partially Implemented** | Change register: 38 entries at assessment time (CL-01 to CL-38), each with reason, outcome and rollback; 36 implemented, CL-23 and CL-31 not; offline IDS testing before go-live (CL-12); IR-01 and IR-03 used the register to classify "unplanned/unapproved" | **1-5-1 / 1-5-2:** requirements defined and applied; every change registered. **Gaps:** approvals were not always obtained from all designated approvers before execution, and some were recorded retrospectively; firewall changes were validated in production with rollback, not in a separate test environment (1-5-3-2); configuration-change detection is manual (1-5-3-5) |
| **2-1 Asset Management** | Undocumented devices; the inventory is the basis of every later decision; S4 was a non-inventory device | 2-1-1-1, 2-1-1-2, 2-1-1-4, 2-1-1-5 | **Partially Implemented** | Appendix A (11 assets, incl. six field I/O devices absent from the compose file); discovery (T2_01); IR-04 (unknown MAC flagged against the inventory) | **2-1-1-1:** an electronic inventory exists and was used in IR-04. **2-1-1-2** (automated inventory collection): **Not met.** Discovery was a one-off scan, and ARP events are compared with the inventory manually. **Other gaps:** no named asset owners (2-1-1-4); criticality ranked per vulnerability, not owner-approved per asset (2-1-1-5) |

## C.2 Remediation plan (prioritised by plant risk)

"Addresses" lists the sub-controls an action works towards. An action does not close a control until the evidence shows that the control is met.

| # | Action | Addresses | Owner role | When | Status (18 Nov 19:29) |
|---|---|---|---|---|---|
| 1 | Default passwords changed, VNC password set, S2 run (done). Next: replace the firewall manager's session key (CL-23); add lockout or rate limiting where supported | 2-2-1-3 (met); 2-2-1-4; 2-2-1-7, 2-2-1-8 | Network Security Engineer | Next maintenance window | **Partly done** |
| 2 | Blind S1/S4 re-test done. Next: the observer records notice times and classification in real time, preserves evidence and contains | 2-12-1-7 | SOC Analyst | Next exercise | **Partly done** |
| 3 | Run the integrity check and watcher every minute with alert forwarding; alert on non-inventory MACs | 2-11-1-3, 2-11-1-5, 2-11-1-8, 2-1-1-2, 1-5-3-5 | SOC Analyst | Short term | Open (design ready, CL-31) |
| 4 | Change-window awareness in the IDS: writes outside an approved window become priority 1 (duplicates already removed; threshold approach rejected) | 2-11-1-7, 1-5-2 | SOC Analyst | Short term | Open |
| 5 | Move the HMI into an operations zone; limit R1 to the needed function codes (protocol-aware firewall); firewall UI on a management address only; new session key | 2-4-1-13, 2-4-1-14, 2-3-1-2 | Network Security Engineer | Short term | Open |
| 6 | Fix the IDS variables so the ~30 broken rules load; add the router's ICS interface; SPAN/TAP and a sensor inside the ICS zone; SIEM for login and configuration logs | 2-11-1-1, 2-11-1-5, 2-11-1-7 | SOC Analyst | Medium term | Open |
| 7 | Offline, access-controlled backup store; quarterly restore tests (target < 2 min), done in an agreed window | 2-8-1-1, 2-8-1-4 | Incident & Compliance Lead | Medium term | Open |
| 8 | Communications plan; link to IT IR and the BCP (incl. OT recovery); vendor and corporate access only through a hardened DMZ jump host, with escort and port security | 2-12-1-1, 2-12-1-4, 2-12-1-5, 2-4-1-6, 2-4-1-9 | Incident & Compliance Lead | Medium term | Open |
| 9 | Named asset owners and owner-approved criticality; separate test environment for firewall/PLC changes | 2-1-1-4, 2-1-1-5, 1-5-3-2 | All roles | Governance | Open |

## C.3 OTCC structure reference (paraphrased)

| Level | Controls and sub-controls |
|---|---|
| L1 (High) | 151, including all L2 and L3 controls |
| L2 (Medium) | 117 |
| L3 (Low) | 56 |

**Domains:**
1. Cybersecurity Governance, incl. 1-5 Change Management.
2. Cybersecurity Defense:
   - 2-1 Asset Management;
   - 2-2 Identity and Access Management;
   - 2-3 System and Processing Facilities Protection;
   - 2-4 Networks Security Management;
   - 2-5 Mobile Devices Security;
   - 2-6 Data and Information Protection;
   - 2-7 Cryptography;
   - 2-8 Backup and Recovery Management;
   - 2-9 Vulnerabilities Management;
   - 2-10 Penetration Testing;
   - 2-11 Event Logs and Monitoring Management;
   - 2-12 Incident and Threat Management;
   - 2-13 Physical Security.
3. Cybersecurity Resilience (3-1, BCM aspects).
4. Third-Party Cybersecurity.

The official document is published by the National Cybersecurity Authority of Saudi Arabia (nca.gov.sa).
