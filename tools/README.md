# Tools

All tools are read-only on the plant unless stated otherwise. They are run on the lab VM.

| Tool | Purpose | Run |
|---|---|---|
| [`soc/soc_watch.py`](soc/soc_watch.py) | Correlation watcher. Prints and logs **new** events since the last run: IDS alerts, firewall drops, ARP events, logins (with burst alert), PLC program hash vs. backup, plant health, pressure/level band | `sudo python3 /media/sf_otlab/tools/soc/soc_watch.py` |
| [`soc/soc_monitor_loop.sh`](soc/soc_monitor_loop.sh) | Observer console: runs the watcher about every 13 s with its own state file, marks new events with `>>>`, and keeps a rolling packet capture on the DMZ interface | `sudo OBSERVER="SOC Analyst" bash /media/sf_otlab/tools/soc/soc_monitor_loop.sh` |
| [`soc/hmi_read_pl.sh`](soc/hmi_read_pl.sh) | Helper copied into the HMI container: one Modbus FC4 read of IR108–109 (pressure, level) using bash `/dev/tcp` | used by the watcher |
| [`cl10_verify.sh`](cl10_verify.sh) | Verifies credential changes **without reading or recording any password**. Each stored credential field is HMAC'd with a random root-only key; only `CHANGED`/`UNCHANGED` is printed | `sudo bash cl10_verify.sh snapshot`, then `check` after the change, then `clean` |

**Environment variables** for `soc_watch.py`:
- `SOC_WATCH_STATE`: the state file. Use a separate one per console.
- `SOC_WATCH_LOG`: the output log (default `evidence/soc/soc_live.log`).

**Baseline constants** in `soc_watch.py`. Change them when adapting the watcher to another plant:
- the approved program SHA-256;
- the process band (raw pressure 54,573–55,939; level 28,468–29,213);
- the failed-login burst threshold (3 in 300 s).
