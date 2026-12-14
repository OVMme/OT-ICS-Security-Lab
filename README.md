# OT-ICS-Security-Lab

**OT/ICS security assessment and hardening of a simulated water-treatment process unit.**

An end-to-end OT cybersecurity project on a simulated process plant:
- asset discovery;
- least-privilege segmentation;
- plant-specific intrusion detection;
- four incident-response exercises (two re-run blind);
- a compliance gap assessment against the Saudi NCA **OTCC-1:2022** at criticality level **L1 (High)**.

The plant is a fictional **GC Desalination Plant – Chemical Treatment Unit**, modelled with the open-source [GRFICSv3](https://github.com/Fortiphyd/GRFICSv3) virtual ICS. Every change was made **while the process was running**, with a measured impact on pressure and level.

<p align="center">
  <img src="docs/images/plant_3d_view.png" width="49%" alt="GRFICSv3 3D process view">
  <img src="docs/images/hmi_live_values.png" width="49%" alt="Scada-LTS HMI with live process values">
</p>

## Highlights

- **Default deny with two conduits.** The allow-all firewall was replaced by exact-host rules (HMI → PLC :502, EWS → HMI :8080) and a logged drop for ICS-originated traffic. Verified from both sides; the HMI's Modbus session survived every change; pressure and level did not move.
- **Baseline-driven Suricata rules.** Seven custom signatures built from the observed Modbus baseline (one client, one server, no writes). They flag writes to the stop and manual-mode coils, hidden set-points, operator set-point changes and any DMZ host knocking on the control zone. Tested offline and live: 0 false positives on baseline traffic; alerts within 6 ms of each write.
- **Correlation watcher for a lab without a SIEM.** One read-only script merges IDS alerts, firewall drops, ARP events, login attempts (with burst alerting), the PLC program hash against the approved backup, and the reactor's pressure/level band.
- **Four incident scenarios with blind re-tests.** Rogue device, unplanned Modbus write, unapproved PLC program change and default-credential login. Each has a timeline, evidence, containment, recovery and lessons learned. Mapped to MITRE ATT&CK for ICS v20.1.
- **Honest results.** Results distinguish tooling detection from human response and blind tests from controlled runs. They also report what did *not* work: the IDS was blind to the PLC program upload, and in the blind test the rogue device was not contained by the observer for 38 minutes.

## Results

| Area | Before | After |
|---|---|---|
| Firewall | Shipped "TEMP – allow all" rule | Default deny; 2 exact conduits; ICS-outbound logged drop |
| Credentials | Factory defaults; engineering desktop without password | 5 accounts rotated and verified by login; VNC password required |
| Detection | Generic rules: fire on every HMI write, or never | 7 plant-specific signatures; process-band and integrity checks |
| Recovery | No backup | Hash-verified PLC backup; restores measured at 38.3 s and 58.1 s |
| Weak points | 11 found (5 high) | Fixed, mitigated or tracked in the V1–V20 findings register |
| Change control | None | 46-entry change register with outcome and rollback per change |

| Scenario | Detected | Prevented | Time to detect | Note |
|---|---|---|---|---|
| **S4** Unknown device in the DMZ | ✅ IDS C2, firewall drops, ARP | ✅ 0 of 12 attempts connected (blind) | 3.5 s; blind 4.0 s | Observer did **not** contain it for 38 min: a response gap, not a tooling gap |
| **S1** Unplanned Modbus write | ✅ C3/C4/C6 within 2 ms (blind) | ❌ Came from the legitimate HMI | ≈ instant | An alert needs the change register to tell planned from unplanned |
| **S3** Unapproved PLC program change | ✅ Program hash ≠ backup | ❌ | 33 s after upload | **IDS blind**; restored in 58.1 s |
| **S2** Old default password | ✅ `AUTH … FAILED` | ✅ 2 of 2 rejected | ≤ 8 s | No lockout in any product; burst alert added |

**OTCC-1:2022 at L1:** 8 subdomains assessed, all partially implemented, each with a remediation plan.

## Architecture

```mermaid
flowchart LR
  subgraph DMZ["DMZ / supervisory – 192.168.90.0/24"]
    HMI["HMI – Scada-LTS<br/>192.168.90.107"]
    ROGUE["Unknown device – test S4<br/>192.168.90.66"]
  end
  subgraph RTR["Router / firewall"]
    FW["iptables: default DROP + log<br/>Suricata + 7 custom rules<br/>ARP monitor"]
  end
  subgraph ICS["Control zone – 192.168.95.0/24"]
    PLC["PLC – OpenPLC<br/>192.168.95.2"]
    EWS["Engineering workstation<br/>192.168.95.5"]
    IO["6 field I/O devices<br/>192.168.95.10 – .15"]
  end
  HMI -->|"R1: Modbus/TCP 502"| FW
  FW -->|"R1"| PLC
  EWS -->|"R2: HTTP 8080"| FW
  FW -->|"R2"| HMI
  ROGUE -.->|"dropped, IDS C2 + ARP alert"| FW
  PLC --- IO
  EWS --- PLC
```

| Before | After |
|---|---|
| ![Before](docs/figures/network_before.svg) | ![After](docs/figures/network_after.svg) |

<p align="center">
  <img src="docs/images/soc_detection_rogue_device.png" width="49%" alt="Watcher during S4: IDS C2, firewall drops, ARP event">
  <img src="docs/images/soc_detection_plc_program_change.png" width="49%" alt="Watcher during S3: PLC program differs from backup">
</p>

## Documentation

Start with the [executive summary](docs/00-executive-summary.md). The full index is in [`docs/`](docs/README.md).

| Document | Contents |
|---|---|
| [Scope and methodology](docs/01-scope-and-methodology.md) | Rules of engagement, process-safety controls, test-integrity classes |
| [Asset inventory (Appendix A)](docs/02-asset-inventory.md) | 11 assets, Purdue levels, Modbus baseline, weak points |
| [Network hardening](docs/03-network-hardening.md) | Firewall design and verification, credentials, remote access, recovery time |
| [Detection engineering](docs/04-detection-engineering.md) | Rule review, custom rules v2 → v3, tests, SOC watcher, blind spots |
| [Incident response](docs/05-incident-response.md) | IR-01 to IR-04, blind re-tests, ATT&CK mapping, OT playbook |
| [OTCC gap assessment (Appendix C)](docs/06-otcc-gap-assessment.md) | Eight subdomains at L1 with remediation plan |
| [Findings register](docs/07-findings-register.md) | V1–V20 with status |
| [Change register (Appendix B)](docs/08-change-register.md) | CL-01 to CL-46 |
| [Recommendations and lessons](docs/09-recommendations-and-lessons.md) | Prioritised actions, limitations, lessons learned |
| [Evidence index (Appendix D)](docs/10-evidence-index.md) | Claim → evidence file |

## Repository layout

```
docs/        Technical documentation, appendices, figures and screenshots
config/      Firewall configuration history and Suricata rule sets
tools/       SOC watcher, observer console, credential-change verifier
scenarios/   Exercise kits (S1, S3, S4), blind-test scheduler and observer tooling
demo/        Guided demonstrations and read-only diagnostics
lab/         Lab build scripts, post-boot runbook, GRFICSv3 reference notes
evidence/    Raw evidence: discovery, baselines, IDS tests, incident logs, verification
```

## Running it

> ⚠️ **Use an isolated lab only.** The scenario kits simulate attacks on a PLC: Modbus writes, a program upload and a rogue device. Never run them against real equipment. See [SECURITY.md](SECURITY.md).

1. **Deploy GRFICSv3** in an Ubuntu VM. The scripts assume the compose directory `~/grfics`; see [`lab/`](lab/README.md).
2. **Make this repository available at `/media/sf_otlab`** in the VM. Use either:
   - a VirtualBox shared folder named `otlab`, or
   - a symlink: `sudo ln -s /path/to/repo /media/sf_otlab`.
3. **Apply the hardening:** firewall rules R1–R3 and the Suricata rules ([`config/`](config/README.md)).
4. **Run:**

```bash
bash /media/sf_otlab/demo/demo_S4.sh --check     # read-only pre-flight: containers, firewall, IDS, process band
bash /media/sf_otlab/demo/demo_features.sh       # 8-part guided tour of the security controls
bash /media/sf_otlab/demo/ids_console.sh         # second terminal: live IDS alerts
bash /media/sf_otlab/demo/demo_S4.sh             # live S4: rogue device → detect → investigate → contain → verify
```

`demo_S4.sh` only adds and then removes the test container `vendor-laptop`. It never changes firewall rules, IDS rules, the PLC or the HMI. More detail: [`demo/README.md`](demo/README.md).

## Skills demonstrated

- OT asset discovery with safe, low-rate probing
- Modbus/TCP traffic baselining
- Purdue/IEC 62443 zones and conduits
- iptables least privilege on a live process
- Suricata rule engineering (MBAP byte offsets, `no_stream` de-duplication)
- Offline replay testing
- Detection-latency measurement
- PLC integrity monitoring
- Backup and recovery timing
- Blind exercise design
- Evidence preservation
- OT incident playbooks
- MITRE ATT&CK for ICS mapping
- NCA OTCC-1:2022 gap assessment
- Change control

## Credits and license

- **Lab platform:** [GRFICSv3](https://github.com/Fortiphyd/GRFICSv3) by Fortiphyd Logic (GPL-3.0). This repository does not redistribute GRFICSv3 code.
- **Third-party components and trademarks:** see [NOTICE.md](NOTICE.md).
- **License:** original documentation and scripts are released under the [MIT License](LICENSE).
