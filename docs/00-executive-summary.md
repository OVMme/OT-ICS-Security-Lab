# Executive Summary

**Plant:** GC Desalination Plant – Chemical Treatment Unit (lab model: GRFICSv3)
**Criticality:** OTCC L1 (High)
**Assessment:** 17–18 Nov 2026 (lab status as of 18 Nov 19:29)
**Documentation revised:** December 2026

**Why it matters.** The unit doses the chemicals that make the water safe. Whoever can command its controller (PLC) can open valves, change pressure set-points or stop the process.

## Before (17 Nov)

- The firewall between the supervisory side and the process side **allowed everything**.
- Every system used its **factory password**, and the engineering desktop had **no password at all**.
- An IDS and an ARP monitor were running, but nobody reviewed them, and the IDS rules did not know the plant.
- The assessment found **11 weak points, 5 of them high risk** ([Appendix A.5](02-asset-inventory.md#a5-weak-points-and-risk-ranking)). Nine more were indexed later ([findings register](07-findings-register.md)).

## After (18 Nov), without stopping the plant

- **Network:** default deny. Only two connection types may cross the boundary: HMI → PLC (Modbus) and EWS → HMI (web). Pressure and level showed no material shift; the HMI's Modbus session survived every change.
- **Monitoring:** 7 plant-specific IDS signatures plus a correlation watcher for program changes, the process band, logins and new devices. The watcher runs while an analyst has it open; automation is designed but not installed.
- **Access:** all five factory passwords replaced, each verified by a login. The engineering remote desktop now requires a password.
- **Recovery:** the PLC program is backed up and hash-verified. Measured restores took **38.3 s** and **58.1 s**.

## What the tests showed

| Incident | Outcome |
|---|---|
| Unknown device plugged into the DMZ (S4) | **Blocked and detected.** Blind test: 0 of 12 attempts connected; first alert after 4.0 s. **Not removed by the observer for 38 minutes** |
| Unplanned command to the PLC (S1) | **Detected.** Blind test: all 3 writes alerted within 2 ms. Cannot be blocked without cutting off the operators |
| PLC program changed without approval (S3) | **Detected** by the hash check 33 s after the upload; **restored in 58 s**. The IDS could not see it |
| Login with an old factory password (S2) | **Rejected** (2 of 2) and flagged within 8 s. There is still no lockout |

## Compliance (NCA OTCC-1:2022, L1)

All 8 assessed subdomains are **partially implemented**; none is fully implemented ([Appendix C](06-otcc-gap-assessment.md)).

## Priority decisions for management

1. **This week:** replace the firewall manager's public session key in a short maintenance window. A forged session bypasses the new password.
2. **This week:** run the checks automatically and **forward alerts to an on-call analyst**, with a response target.
3. **Next month:** a planned-maintenance window for PLC restores, with operations warned.
4. **Next quarter:** a monitoring point inside the control network and a SIEM; move the HMI out of the DMZ; vendor access through a jump host.

Details: [Recommendations](09-recommendations-and-lessons.md).
