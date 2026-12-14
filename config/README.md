# Configuration

## Firewall (`firewall/`)

[`firewall/history/`](firewall/history/) holds snapshots of the router's firewall configuration store (`/etc/firewall/config.json`), saved before and after each change:

| File | State |
|---|---|
| `config_before_task3_*.json` | As shipped: TEMP allow-all only |
| `config_pre_CL07_*.json` | Before R1/R2 |
| `config_pre_CL08_*.json` | R1/R2 added, allow-all still present |
| `config_pre_CL09_*.json` | Allow-all removed |
| `config_after_task3_firewall_*.json` | Final: R1, R2, R3 |

User password hashes in these files are replaced with `[REDACTED password hash]`.

**Final rule set** (all interfaces, by exact host address):

| # | Action | Source | Destination | Port | Comment |
|---|---|---|---|---|---|
| R1 | ACCEPT | 192.168.90.107/32 (HMI) | 192.168.95.2/32 (PLC) | tcp/502 | Baseline conduit |
| R2 | ACCEPT | 192.168.95.5/32 (EWS) | 192.168.90.107/32 (HMI) | tcp/8080 | Engineering conduit |
| R3 | DROP (logged) | 192.168.95.0/24 | any | all | Overrides the product's built-in ICS → anywhere ACCEPT |

**Applying the rules on a fresh GRFICSv3 router:** add R1–R3 in the firewall UI ("All Interfaces" section), apply, and then delete the shipped TEMP allow-all rule. Order of work: R1 + R2 → verify that the HMI still polls → delete allow-all → verify → R3 → verify. Full procedure and verification: [Network hardening](../docs/03-network-hardening.md#33-firewall-rules).

## Suricata (`suricata/`)

| File | Content |
|---|---|
| [`ot_custom_v3.rules`](suricata/ot_custom_v3.rules) | **Current** rule set: 7 signatures (C1–C6, C5b), SIDs 9100001–9100007 (CL-30) |
| [`ot_custom_v2.rules`](suricata/ot_custom_v2.rules) | Previous rule set C1–C4 (CL-12), kept for rollback |
| [`c3_variants.rules`](suricata/c3_variants.rules) | Test variants that showed Suricata 7.0.10's `modbus: access write, address N` does not match FC5/FC6 single writes |

**Deploy** (replaces the router's custom-rules file and reloads Suricata without a restart):

```bash
docker cp config/suricata/ot_custom_v3.rules router:/etc/suricata/rules/local.rules
docker exec router pkill -USR2 Suricata-Main
```

**Assumptions in the rules:**
- HMI = 192.168.90.107, PLC = 192.168.95.2, DMZ = 192.168.90.0/24, ICS = 192.168.95.0/24.
- Suricata listens on the router's DMZ interface.

Adapt the addresses for another plant. Rule design and test results: [Detection engineering](../docs/04-detection-engineering.md).
