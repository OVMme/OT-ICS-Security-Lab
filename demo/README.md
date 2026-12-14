# Demonstrations

Two guided demonstrations, plus read-only diagnostics. Run them in the lab VM terminal as the normal user. The user must be in the `docker` group; no sudo or password is needed. Every run is logged to `demo/logs/`.

## `demo_S4.sh`: live rogue-device scenario (about 2 minutes)

Flow: **prevent → detect → investigate → contain → verify.**

```bash
bash /media/sf_otlab/demo/demo_S4.sh --check              # read-only pre-flight only
bash /media/sf_otlab/demo/demo_S4.sh                      # guided (Enter between steps)
bash /media/sf_otlab/demo/demo_S4.sh --auto               # no pauses
bash /media/sf_otlab/demo/demo_S4.sh --check --fix-plant  # recover the plant if pre-flight finds a problem
```

**Pre-flight checks:**
- containers;
- firewall rules R1–R3;
- IDS rules loaded;
- PLC port 502;
- field-device servers live (values not frozen);
- program hash;
- pressure/level in band.

If anything fails, the script stops before the live part.

**`--fix-plant` handles three cases:**
- the PLC runtime has stopped (restart the PLC container);
- the field-device servers are stale (replace them);
- the process is out of band (restart the physics process, then replace the device servers).

It waits for the process to return to its band.

| Step | Shows |
|---|---|
| Pre-flight | Green checks, `READY FOR THE DEMO` |
| 1 Normal state | Plant line; only two flows may cross into the control zone |
| 2 Attack | The vendor laptop tries PLC:502, PLC:8080, EWS:5900: all "no connection" |
| 3 Detect | IDS C2 alerts, firewall drops, ARP event, "first alert after X s" |
| 4 Investigate | Device MAC compared with the asset inventory: **not in the inventory** |
| 5 Contain | Device removed (in a real plant: disable the switch port and find the person) |
| 6 Verify | Device gone, no new attempts, program unchanged, process in band |

The script only adds and removes the test container. Firewall rules, IDS rules, the PLC and the HMI are never changed. If a run is interrupted, remove the device with `bash /media/sf_otlab/scenarios/kits/S4_vendor_laptop_remove.sh`.

## `demo_features.sh`: tour of the security controls (6–7 minutes)

```bash
bash /media/sf_otlab/demo/demo_features.sh               # tour + live S4
bash /media/sf_otlab/demo/demo_features.sh --no-attack   # read-only tour
bash /media/sf_otlab/demo/demo_features.sh --auto        # no pauses
```

| Part | Area | Content |
|---|---|---|
| 1 | Network security | Containers, zones, addresses, health |
| 2 | Network security | Firewall rules with packet counters |
| 3 | SOC | The 7 custom IDS signatures and their alert counts |
| 4 | SOC | ARP monitor events vs. the asset inventory |
| 5 | Incident response | PLC program hash vs. the approved backup |
| 6 | SOC | Three live pressure/level readings against the band |
| 7 | Hardening and change control | Credential hardening and the latest change-register entries |
| 8 | Incident response + SOC | Live S4 (`demo_S4.sh`) |

## `ids_console.sh`: live IDS alerts

Open it in a second terminal before the live part:

```bash
bash /media/sf_otlab/demo/ids_console.sh            # alerts from now on (Ctrl+C to stop)
bash /media/sf_otlab/demo/ids_console.sh --last 10  # last 10 alerts, then live
```

## Read-only diagnostics

| Script | Shows |
|---|---|
| `diag_plant.sh` | Where the plant chain is broken (processes, sockets, logs, short capture) |
| `plc_status.sh` | PLC runtime and settings |
| `sim_status.sh` | Simulation container processes |
| `process_trend.sh` | Six FC4 reads, 3 s apart, to see whether values move |
| `post_check.sh` | PLC port, MAC and the latest ARP/IDS/firewall events |

## Maintenance (changes the lab)

| Script | Purpose |
|---|---|
| `fix_device_servers.sh` | Replace stale field-device Modbus servers in the simulation container (CL-40) |
| `set_default_kernel.sh` | Make kernel 7.0.0-31 the GRUB default (CL-46) |

## Troubleshooting

- **Saved state:** do not close the VM with "Save the machine state" before a demonstration. A resumed VM can have a stopped PLC runtime and stale device servers, so run `--check` first.
- **Terminal:** if Enter prints `^M`, type `stty sane` and press Ctrl+J.
- **Recorded results:** the three recorded demonstration runs blocked 12/12 attempts. The first C2 alert came 3.6–5.1 s after the device joined (CL-41 to CL-43). Each run reports its own value.
