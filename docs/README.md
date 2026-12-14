# Documentation

Suggested reading order: start with the executive summary, then follow the workstreams.

| # | Document | Contents |
|---|---|---|
| 0 | [Executive summary](00-executive-summary.md) | Before/after, test results, priority decisions |
| 1 | [Scope and methodology](01-scope-and-methodology.md) | System under assessment, roles, rules of engagement, safety controls, test-integrity classes |
| A | [Asset inventory and Modbus baseline](02-asset-inventory.md) | Discovery method, 11 assets, Purdue levels, normal Modbus behaviour, weak points V1–V11 |
| 3 | [Network hardening](03-network-hardening.md) | Zones and conduits, firewall rules and verification, PLC least functionality, credential rotation, remote access, session key, recovery time |
| 4 | [Detection engineering](04-detection-engineering.md) | Built-in rule review, custom Suricata rules v2 → v3, test results, SOC watcher, blind spots, continuous-monitoring design |
| 5 | [Incident response exercises](05-incident-response.md) | Scenarios S1–S4 (IR-01 to IR-04), blind re-test, ATT&CK for ICS mapping, OT playbook |
| C | [OTCC gap assessment](06-otcc-gap-assessment.md) | NCA OTCC-1:2022 at L1: eight subdomains, remediation plan |
| 7 | [Findings register](07-findings-register.md) | V1–V20 and temporary controls, with current status |
| B | [Change register](08-change-register.md) | CL-01 to CL-46 ([CSV](change-register.csv)) |
| 9 | [Recommendations and lessons](09-recommendations-and-lessons.md) | Prioritised actions, operational events, limitations, lessons learned |
| D | [Evidence index](10-evidence-index.md) | Which evidence file supports which claim |

**Figures:** [`figures/`](figures/) (network before/after) and [`images/`](images/) (screenshots; project code in rule messages redacted).
