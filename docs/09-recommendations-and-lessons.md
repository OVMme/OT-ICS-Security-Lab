# 9. Recommendations, Limitations and Lessons Learned

## 9.1 Recommendations for plant management

| Priority | Action | Risk reduced | Downtime | Cost / effort |
|---|---|---|---|---|
| **1 – this week** | Replace the firewall manager's public session key in a short window. Add login lockout or rate limiting where the products allow it | V4, V15: forged sessions, unlimited guessing | Estimated ~10–30 s without HMI data during the router re-creation (planning estimate, not measured) | ~1 h of staff time |
| **2 – this week** | Run the SOC watcher (program integrity, process band, login bursts) automatically every minute, and **forward alerts to an on-call analyst** with a response target. Never suspend hosts that run plant or monitoring software | S3 program tampering and V20 process upsets found within about 1 minute instead of "when someone looks" (V20 took ~90 min; the S4 device stayed 38 min) | None | Configuration only |
| **3 – next month** | Make the IDS aware of approved change windows; alarm on unknown MACs | Unplanned writes (S1), rogue devices (S4) | None | Configuration only |
| **4 – next quarter** | Mirror port or TAP plus a second IDS sensor inside the control zone; SIEM for login and configuration logs | IDS blind spots: field I/O, uploads, logins | Short planned window to cable the mirror | One switch port or TAP; ~4 GB RAM |
| **5 – next quarter** | Move the HMI into an operations zone; protocol-aware firewall limiting the HMI to the needed Modbus functions; firewall manager on a management address only | V2, V4, V6 | Planned window (HMI move) | Moderate |
| **6 – governance** | Offline, access-controlled backup store; quarterly timed restore drills in a maintenance window (target < 2 min, never two restarts back to back); vendor-access procedure through a jump host; named asset owners; IR communications plan | Recovery and compliance gaps (OTCC 2-8, 2-12, 2-1) | Drill windows | Low |

## 9.2 Operational events during the assessment

These were not attacks, but they are real monitoring lessons.

**Plant upset after the lab host slept (V20).**
- After about 9 hours of host sleep, the simulated reactor ran to its limits (3,200 kPa, 100 % level) from 12:19:34.
- It was **noticed on the HMI at 13:50, about 90 minutes after onset**. The watcher kept reporting "healthy" because it did not look at process values.
- Recovery (CL-34) had two steps: restart the simulator, then the field-device servers, which had kept dead connections.
- The plant was **back in band at 14:09:18**, 23.2 s after the second step and about 110 minutes after onset.

**PLC web interface hang (V18).**
- The PLC's web server held a lock while it waited, with no timeout, for its own runtime. Every login ended on an endless loading page, while the process kept running normally.
- It was freed by closing one stuck internal connection, with no restart (CL-33).
- The engineering interface is a single point of failure for stop/start and password changes.

**Resume from a 24-day saved state (CL-40).**
- The PLC runtime had stopped and the field-device servers were stale.
- The pre-flight check of the demonstration script detected both before anything else ran.
- The recovery sequence was automated in [`demo_S4.sh --check --fix-plant`](../demo/demo_S4.sh).

## 9.3 Limitations

- **Simulated plant:** all timings come from a lab, not from real equipment.
- **Monitoring was not continuous.** Detection times come from the observer console, which runs the watcher about every 13 s while someone has it open. The continuous monitor (CL-31) was designed but **not installed**.
- **Initial runs were not blind.** The first runs of S1, S3 and S4 were run and monitored by the same operator. The blind re-test covered S1 and S4. S2 was a controlled test.
- **The human side of detection was not recorded.** In the blind re-test the observer's personal notice times and classifications were not recorded, so human detection is not demonstrated: only tooling detection is.
- **Open points:** the identity behind one successful PLC login during S2 (14:43:49) was not recorded (IR-02); the firewall-UI session key (CL-23) remains open.

## 9.4 Lessons learned

1. **Baseline first, rules second.** Every useful detection came from knowing that the plant has exactly one Modbus client, one server and no writes in normal operation. Generic ICS rules alerted on everything or on nothing.
2. **The firewall prevents; the IDS explains.** In S4 the firewall stopped every attempt, but only the IDS and ARP monitor told the analyst *what* was happening and *where* it came from.
3. **Some attacks cannot be blocked at the network layer.** S1 came from the legitimate HMI. Telling it apart from an operator action needs process context: the change register, change windows and operator identity.
4. **Integrity checks catch what the network cannot.** A one-line comment change to the PLC program was invisible to the IDS and to the operator. Only the hash check caught it.
5. **Detection is not response.** In the blind test the tooling alerted within 4 s, but the device stayed connected for 38 minutes. Containment needs alert forwarding, an owner and a response target.
6. **Recovery has its own risk.** Each PLC restore dipped reactor pressure; two restarts close together doubled the dip.
7. **Monitor the process, not just the network.** A 90-minute process upset went unnoticed while every network and container check was green.
8. **Change control is what makes alerts meaningful.** Every write and upload was classified as planned or unplanned by checking the change register.
