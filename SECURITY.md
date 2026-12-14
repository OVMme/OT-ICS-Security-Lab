# Safe and Responsible Use

This repository documents a security assessment of a **simulated** industrial process. Some scripts deliberately generate attack-like activity so that detection and response can be tested.

| Script | What it does |
|---|---|
| `scenarios/kits/S1_*` | Sends Modbus write requests to a PLC (designed as no-op writes: each value is read first and written back unchanged) |
| `scenarios/kits/S3_actor_upload_cli.sh` | Replaces the active PLC program and restarts the PLC runtime |
| `scenarios/kits/S4_*`, `demo/demo_S4.sh` | Attach a temporary container to the DMZ that attempts connections into the control zone |
| `demo/fix_device_servers.sh`, `demo/demo_S4.sh --fix-plant` | Restart lab simulation components |

**Rules for use:**
- Run these scripts **only in an isolated lab** that you own or are authorized to test, such as a local GRFICSv3 deployment.
- **Never** point them at production OT/ICS equipment or any network you are not authorized to test. Writing to a real PLC or restarting it can cause physical harm.
- Review every script before running it. Paths assume the repository is mounted at `/media/sf_otlab` and GRFICSv3 is deployed in `~/grfics`.
- Do not store credentials in this repository. The tooling never reads or prints passwords. [`tools/cl10_verify.sh`](tools/cl10_verify.sh) compares keyed fingerprints only.

**Weaknesses in third-party software.** The findings describe weaknesses of the GRFICSv3 training environment as deployed, for example plain-text PLC password storage and a public session-signing key in the default compose file. They are documented for defensive learning. Report issues in those projects to their maintainers.
