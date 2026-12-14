# Appendix A – OT Asset Inventory and Modbus Baseline

**Plant:** GC Desalination Plant – Chemical Treatment Unit (GRFICSv3 lab, VM `GRFICS-Lab`)
**Assessment date:** 17–18 Nov 2026 (UTC+3) · **Criticality:** L1 (High)
**Plant status during discovery:** all five containers healthy before, during and after every activity.

## A.1 Method

| Step | What was done | Tool / location | Impact control |
|---|---|---|---|
| Tools | nmap 7.80, tcpdump 4.99.1 and netcat-openbsd on the EWS (change CL-05); Wireshark/TShark 4.2.2 on the analyst VM | `apt` inside the EWS (192.168.95.5) | Change registered before install |
| Devices | Host discovery only: `nmap -sn`, ARP on the ICS segment, ping probes across the router to the DMZ | From the EWS | No port probes at this stage; ≤ 20 packets/s |
| Ports | TCP connect scan of 34 selected IT and ICS ports (incl. 102, 502, 20000, 44818, 47808), **one host at a time** | From the EWS | ≤ 10 packets/s, no parallelism, 5 s pause between hosts; **no version probing against the PLC** |
| Capture | tcpdump on the router's DMZ interface (`tcp port 502`) and ICS interface (all traffic), 300 s | Router container | Passive only |
| Analysis | TShark statistics and a Python field export. Register meanings were taken from the PLC program on the EWS (`chemical.st`, SHA-256 `943ba245…`) | Analyst VM | Offline |
| Weak points | Read-only inspection of the running configuration: firewall rules, listening sockets, PLC settings database, process lists | `docker exec` (read-only commands) | **No logins attempted, no writes** |

Raw outputs: [`evidence/asset-discovery/`](../evidence/asset-discovery/) and [`evidence/workstreams/T2_*`](../evidence/workstreams/). Packet captures are kept privately and not published; their statistics are in [`evidence/modbus-baseline/`](../evidence/modbus-baseline/).

## A.2 Discovered hosts

| Network | Live addresses (17 Nov 2026 23:54 – 18 Nov 00:06) |
|---|---|
| ICS 192.168.95.0/24 | .1, .2, .5, .10, .11, .12, .13, .14, .15, .45, .200 (11 addresses) |
| DMZ 192.168.90.0/24 | .1, .107, .200 (3 addresses) |

- **Router:** .1 and .200 in both networks (gateway alias plus interface address; same MAC).
- **Simulation container:** .10–.15 and .45 share one MAC (`56:DE:2A:E4:A9:E4`). The container hosts the six field I/O devices as IP aliases, each with its own Modbus server.
- **Names:** hostnames come from the lab DNS (plc, EWS, simulation, router); the HMI has no DNS name. The field-device names come from the GRFICSv3 simulation source. No Modbus device-identification query was sent, to keep probing low.

## A.3 Asset inventory

| # | Device | Address | Network | Purdue level | Function | Open ports | Protocols | Weak points (risk) |
|---|---|---|---|---|---|---|---|---|
| 1 | PLC – OpenPLC runtime, program "Chemical Reactor" | 192.168.95.2 | ICS | L1 Basic control | Controls feed, purge and product valves and reactor pressure/level; polls the six field devices every 100 ms | 502, 8080 | Modbus/TCP server, HTTP (web admin) | V1 H, V2 H, V5 H, V10 M, V11 L |
| 2 | Field I/O "Feed 1" | 192.168.95.10 | ICS | L0 Process | Feed-1 valve position and flow; valve set-point | 502¹ | Modbus/TCP server | V8 M |
| 3 | Field I/O "Feed 2" | 192.168.95.11 | ICS | L0 | Feed-2 valve/flow | 502¹ | Modbus/TCP | V8 M |
| 4 | Field I/O "Purge" | 192.168.95.12 | ICS | L0 | Purge valve/flow | 502¹ | Modbus/TCP | V8 M |
| 5 | Field I/O "Product" | 192.168.95.13 | ICS | L0 | Product valve/flow | 502¹ | Modbus/TCP | V8 M |
| 6 | Field I/O "Reactor" (tank) | 192.168.95.14 | ICS | L0 | Reactor pressure and liquid level | 502¹ | Modbus/TCP | V8 M |
| 7 | Field I/O "Analyzer" | 192.168.95.15 | ICS | L0 | Purge composition A/B/C | 502¹ | Modbus/TCP | V8 M |
| 8 | Process simulation (lab harness) | 192.168.95.45 | ICS | L0 (lab) | Physics model and 3D web view; serves 80 and a raw simulator socket (55555) on all its addresses, incl. .10–.15 | 80, 55555 | HTTP, raw TCP | Lab artefact, outside plant scope (noted, not ranked) |
| 9 | Engineering workstation (EWS) | 192.168.95.5 | ICS | L2 Engineering | Holds the PLC source and OpenPLC Editor; programs the PLC, configures the HMI | 5900, 6080 | VNC (RFB), HTTP/WebSocket (noVNC) | V1 H, V3 H |
| 10 | HMI – Scada-LTS | 192.168.90.107 | **DMZ** | Belongs at **L2**, placed at L3.5 | Operator monitoring and control; Modbus client of the PLC (polls every 2 s) | 8080 (MySQL 3306 bound to localhost only) | HTTP, Modbus/TCP client | V5 H, V6 M, V7 M |
| 11 | Router – iptables firewall + web UI, Suricata 7.0.10 IDS, dnsmasq 2.90 DNS | 192.168.95.200 / .1; 192.168.90.200 / .1 | ICS + DMZ (boundary) | L3.5 boundary | Only path between DMZ and ICS; NAT; DNS forwarder | 53, 5000 (on every zone address) | DNS, HTTP (Flask UI) | V1 H, V4 H, V9 M, V10 L |

¹ The shared simulation container (row 8) also binds TCP 80 and 55555 on the aliases .10–.15. These are lab-harness ports, not field-device services.

**Closed ICS ports.** These TCP ports were checked and **found closed on every host**: 102 (S7), 20000 (DNP3), 44818 (EtherNet/IP), 47808 (BACnet), 4840 (OPC UA), 2404 (IEC-104), 1883 (MQTT). BACnet/IP normally uses **UDP** 47808, which was not scanned, so BACnet/IP is **unverified**. The PLC's own settings agree: DNP3 disabled, EtherNet/IP disabled, S7 (snap7) off, Modbus on 502 enabled.

## A.4 Normal Modbus behaviour (baseline)

Capture: 298 s on the DMZ side; 1,346 packets; 900 Modbus PDUs (450 requests, 450 responses); 0 exceptions. Statistics: [`T2_modbus_baseline_stats.md`](../evidence/modbus-baseline/T2_modbus_baseline_stats.md).

| Item | Observed |
|---|---|
| Client | HMI 192.168.90.107 only. One client–server pair crosses the DMZ–ICS boundary, in one persistent TCP session (HMI source port 43138) |
| Server | PLC 192.168.95.2:502 only, Unit ID 1 |
| Path | DMZ → router → ICS (the only Modbus traffic that crosses the firewall) |
| Frequency | One poll cycle of 3 requests every **2.0 s** (min 1.43 s, max 2.56 s); 1.5 requests/s, ≈ 0.35 kB/s |
| Writes | **None** in the window. Writes (FC 6/16) are expected only when an operator changes a set-point |

| FC | Function | Start address | Qty | Meaning (from `chemical.st` located variables) |
|---|---|---|---|---|
| 1 | Read Coils | 0 | 41 | %QX0.0–%QX5.0, including `manual_mode` (coil 0) and `run_bit` (coil 40) |
| 4 | Read Input Registers | 100 | 13 | %IW100–112: feed 1/feed 2/purge/product valve position and flow, reactor **pressure** (IR108), **level** (IR109), purge composition A/B/C |
| 3 | Read Holding Registers | 10 | 4 | %QW10–13: manual valve set-points for feed 1, feed 2, purge and product (seen as 0, 0, 65535, 65535) |

**PLC ↔ field-device traffic.** The PLC polls .10–.15 every 100 ms, and this traffic stays inside the ICS segment. The router's ICS-side capture contained **0** of these packets, so neither the firewall nor the IDS sees them. See the blind-spot analysis in [Detection engineering §4.6](04-detection-engineering.md#46-blind-spots).

**What clear-text traffic reveals to an attacker:**
- the PLC address and Unit ID;
- the register ranges the HMI polls;
- live pressure, level, flows, valve positions and set-points;
- the exact 2-second timing that a forged request could hide in.

No frame carries any authentication field.

**What an attacker could change.** Any host that can reach TCP/502 can write:
- coil 0 (switch to manual);
- coil 40 (`run_bit`, which stops the plant);
- holding registers 10–13 (open or close valves directly);
- the internal set-points %MW0–4. For example, `pressure_sp` maps to holding register 1026 under OpenPLC's standard map.

The register names and the unpolled %MW set-points come from inspecting `chemical.st`, not from the traffic.

## A.5 Weak points and risk ranking

Rating = likelihood (how reachable, how easy) × plant impact (safety, availability, water quality). Current status of each item: [Findings register](07-findings-register.md).

| ID | Weak point | Evidence | What an attacker could do | Plant impact | Risk |
|---|---|---|---|---|---|
| V1 | Firewall policy is **allow-all**. The only rule is the shipped "TEMP – allow all traffic for troubleshooting – DO NOT LEAVE IN PRODUCTION" (`-A FORWARD -j ACCEPT` ahead of everything) | `iptables -S FORWARD`, firewall config | Reach the PLC, the EWS's VNC and the field devices from any DMZ or office host | Flat network: one compromised office PC leads straight to the controller | **High** |
| V2 | Modbus/TCP has no authentication or integrity; the PLC listens on 0.0.0.0:502 | Capture; PLC settings | Write coils and registers: stop (`run_bit`), force valves, change set-points | Over-pressure, overflow or loss of treatment; unsafe water | **High** |
| V3 | EWS remote desktop has **no password**: `x11vnc … -rfbport 5900` without `-rfbauth`, noVNC on 6080, both on all interfaces. User `engineer` has full sudo and the published lab default password | Process list, `sudo -l` | Take over the engineering desktop and upload a malicious PLC program with the OpenPLC Editor | Full loss of control integrity | **High** |
| V4 | Firewall management UI listens on every zone (0.0.0.0:5000). The login page **displays** the vendor default credentials, and the session-signing key equals the public placeholder in the official compose file | Login page; compose file | Log in with the defaults, or forge a session without any password, then rewrite or disable the rules | Removes every network control at once | **High** |
| V5 | Default credentials on the PLC and HMI, per the product documentation. The PLC user table holds only the default `openplc` account | Product documentation; PLC user table | Upload or stop the PLC program through the web UI; operate the plant from the HMI | Unauthorized control and process stop | **High** |
| V6 | **Wrong Purdue placement:** the HMI (L2 supervisory) sits in the DMZ (L3.5), so its Modbus must be allowed from the DMZ into the control zone | Inventory row 10; capture path | Pivot from any DMZ host or the HMI to the PLC through the one rule that must stay open | The DMZ stops being a buffer | **Medium** |
| V7 | Process data and set-points sent in clear text | Capture (FC 1/3/4 values) | Reconnaissance; timing for spoofed commands | Enables V2 | **Medium** |
| V8 | Flat ICS segment: PLC, EWS, field I/O and simulation share one subnet; field devices accept unauthenticated writes on 502; PLC ↔ I/O traffic invisible to the firewall and IDS | Sweep; 0 field-device packets at the router | From a compromised EWS, drive valves directly and bypass the PLC | Unsafe operation, undetected | **Medium** |
| V9 | Firewall code always appends `-s 192.168.95.0/24 -j ACCEPT` (ICS → anywhere) after the user rules | Router application code; `iptables -S` | Outbound C2 or exfiltration from a compromised ICS host | Data loss, persistence | **Medium** |
| V10 | Clear-text management: PLC web admin on HTTP 8080 (logins in clear); router DNS forwarder (53) open to both zones (tunnelling path) | Port scan | Sniff PLC admin credentials; covert channel | Supports V5 | **Medium** (PLC HTTP) / **Low** (DNS) |
| V11 | The PLC stores a second, non-running program ("Chemical Plant", `690525.st`) beside the active one | PLC Programs table | Mistaken or malicious reload of the wrong logic | Wrong control behaviour | **Low** |

## A.6 Limitations

- **Default credentials were not tested during discovery** (read-only policy):
  - V4 rests on the login page's own text and the public key in the compose file.
  - V5 rests on the product documentation.
  - Both were later confirmed: by the credential rotation (CL-10) and by scenario S2.
- **Point-in-time scan:** the results reflect 17 Nov 23:54 – 18 Nov 00:06. The simulation's "noise floor" creates short-lived benign devices (ARP churn). None appeared in this sweep, but they may appear in later monitoring.
- **Changing admin addresses:** admin-bridge addresses change on restart. The firewall UI was seen at 172.18.0.4 and later at 172.18.0.2. See the [runbook](../lab/RUNBOOK_post_boot.md).

## A.7 Additional findings

Nine more items (V12–V20) and two temporary lab controls (T1, T2) were indexed during hardening and the exercises. All are listed in the [findings register](07-findings-register.md).
