# GRFICSv3 reference notes

Source: the official repository, github.com/Fortiphyd/GRFICSv3, main branch (read 2026-11-17). These notes record **design intent only**. Every item was confirmed by live discovery before it entered the [asset inventory](../docs/02-asset-inventory.md).

## Intended addressing (docker-compose.yml)

| Container | Zone | IP | Host port |
|---|---|---|---|
| plc (OpenPLC) | ICS 192.168.95.0/24 (macvlan `<nic>.95`) | 192.168.95.2 | 8080 |
| EWS | ICS | 192.168.95.5 | 6080 (noVNC) |
| simulation | ICS | 192.168.95.45 | 80 |
| router (firewall/IDS/DNS) | ICS + DMZ + admin bridge | 192.168.95.200 / 192.168.90.200 / 172.18.x | UI :5000 on the admin bridge |
| HMI (Scada-LTS) | DMZ 192.168.90.0/24 (macvlan `<nic>.90`) | 192.168.90.107 | 6081 |
| kali, caldera | DMZ (.6, .250) | optional attacker tooling, **not started** in this lab | |
| wazuh, zeek | profile `siem` (optional) | 192.168.90.20 / .30 | 5601 |

**Planning note:** the HMI (Purdue L2, supervisory) sits in the DMZ (L3.5). It was flagged as a "wrong place" device and became finding V6.

## Router firewall behaviour (router application)

- Ships with **default UI credentials**, documented as intentionally weak (values not reproduced here).
- `FWUI_SECRET_KEY` in the compose file is a placeholder string, so the session-signing key is public (finding V4).
- Ships with the rule "ACCEPT all → all", commented "TEMP – allow all traffic … DO NOT LEAVE IN PRODUCTION" (finding V1).
- Generated iptables FORWARD order:
  1. `ESTABLISHED,RELATED` accept;
  2. `INVALID` drop;
  3. user rules, top-down;
  4. port-forward accepts;
  5. an **automatic** `-A FORWARD -s 192.168.95.0/24 -j ACCEPT`, so ICS-originated traffic is always allowed (finding V9);
  6. `LOGDROP` (log + drop).

  Consequence: after allow-all is removed, DMZ → ICS is denied unless a rule allows it, but ICS → DMZ stays allowed unless an explicit DROP rule precedes it.
- Default FORWARD policy is DROP; INPUT and OUTPUT are ACCEPT, so the router itself is reachable from all zones.

## Suricata (router)

- Version 7.0.10.
- Bundled GRFICS rules:
  - SID 9000001 alerts on **every** Modbus write to `$MODBUS_SERVER`:502. It fires on normal HMI writes, so it is false-positive-prone.
  - SIDs 9000002–9000004 detect response/request value mismatches.
  - `quickdraw.rules` is the Digital Bond Quickdraw ICS set.
- Bundled SID 2250008 is disabled (false positives on FC3/FC4 responses).
