# Notices and Third-Party Attribution

## License of this repository

The original documentation, scripts and rule files in this repository are released under the MIT License ([LICENSE](LICENSE)).

## Third-party software referenced (not redistributed)

| Component | Role in the lab | Project / license |
|---|---|---|
| GRFICSv3 | Virtual ICS plant: process simulation, PLC program, HMI project, router/firewall UI, container images | Fortiphyd Logic, https://github.com/Fortiphyd/GRFICSv3 (GPL-3.0) |
| OpenPLC | PLC runtime | https://autonomylogic.com/ |
| Scada-LTS | HMI | https://github.com/SCADA-LTS/Scada-LTS |
| Suricata | Network IDS | https://suricata.io/ (OISF) |

**Not distributed here:**
- No source code, container image, PLC program or HMI project from these projects is included.
- The PLC program used in scenario S3 (a comment-only edit of the GRFICSv3 program) is not distributed. To reproduce the scenario, copy the GRFICSv3 program and add one comment line.

**Screenshots** in `docs/images/` show the user interfaces of GRFICSv3, OpenPLC/Scada-LTS and a Linux terminal. They are included for documentation purposes only.

## Standards and frameworks

- **NCA OTCC-1:2022:** *Operational Technology Cybersecurity Controls (OTCC-1:2022)*, National Cybersecurity Authority, Kingdom of Saudi Arabia. Control wording in this repository is paraphrased; control numbers refer to the official document.
- **MITRE ATT&CK for ICS:** technique IDs refer to ATT&CK v20.1. MITRE ATT&CK® is a registered trademark of The MITRE Corporation.
- **IEC 62443** and the **Purdue model:** zone/conduit and level concepts are used descriptively.

## Trademarks

Product names are trademarks of their respective owners and are used here only to identify the software. Their use does not imply endorsement.
