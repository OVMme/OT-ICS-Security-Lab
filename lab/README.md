# Lab Setup

| File | Purpose |
|---|---|
| [`setup/t1_setup_grfics.sh`](setup/t1_setup_grfics.sh) | Builds the plant inside the Ubuntu VM: apt sources, timezone, Docker, the official GRFICSv3 compose file (NIC name adapted), then starts the five plant containers (change CL-03) |
| [`setup/t2_ews_discovery.sh`](setup/t2_ews_discovery.sh) | Low-impact discovery run inside the engineering workstation: host sweep, then a one-host-at-a-time TCP connect scan of selected IT/ICS ports, rate-limited |
| [`RUNBOOK_post_boot.md`](RUNBOOK_post_boot.md) | What to do after every VM boot |
| [`grfics_reference_notes.md`](grfics_reference_notes.md) | Design-intent notes from the GRFICSv3 repository, used to plan discovery (every item was confirmed live before it entered the inventory) |

## Environment

| Item | Value |
|---|---|
| Hypervisor | VirtualBox on a Windows host |
| VM | `GRFICS-Lab`: Ubuntu 24.04.5, 4 vCPU, 8 GB RAM, 60 GB disk, NAT |
| Plant | GRFICSv3 containers `simulation`, `plc`, `HMI`, `EWS`, `router` (optional attacker-tooling containers not started) |
| Compose directory | `~/grfics` |
| Repository mount | `/media/sf_otlab` (VirtualBox shared folder `otlab`, or a symlink) |
| Working kernel | 7.0.0-31 (7.0.0-44 shows a black screen in this VM; see [`demo/set_default_kernel.sh`](../demo/set_default_kernel.sh), CL-46) |

## Rollback points used

| Snapshot | Taken | Purpose |
|---|---|---|
| `baseline` | CL-04 | Clean plant before any change |
| `pre-task3` | CL-06 | Before the firewall changes |
| `pre-plc-restore` | CL-14 | Before stopping the PLC runtime |
| `pre-cl10` | CL-20 | Before credential rotation and the exercises |
| final snapshot | CL-38 | Final assessed state |

Live snapshots are *paused running states*. After restoring one, or after resuming a VM from a saved state, run `demo/demo_S4.sh --check`. Use `--fix-plant` if the process is unreadable or frozen.
