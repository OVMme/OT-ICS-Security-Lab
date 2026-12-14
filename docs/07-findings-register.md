# 7. Findings Register

**How it was built:**
- **V1–V11** come from the initial assessment ([Appendix A.5](02-asset-inventory.md#a5-weak-points-and-risk-ranking)).
- **V12–V20** were indexed during hardening and the exercises, using read-only inspections. No secret value was printed. The one place where a credential's length appeared was redacted.
- **T1–T2** are temporary lab controls opened for the assessment and closed at the end.

The 20 V-numbers are an index, **not** a count of open high risks. Status is as of 18 Nov 2026 19:29.

| ID | Finding | Initial risk | Status | Remediation / reference |
|---|---|---|---|---|
| V1 | Firewall allow-all between DMZ and ICS | High | **Fixed** | Default deny with two conduits (CL-07 to CL-09) |
| V2 | Modbus/TCP has no authentication or integrity | High | **Mitigated** (inherent to the protocol) | Only the HMI can reach PLC:502; C1/C3/C4/C6 detect writes; protocol-aware filtering recommended |
| V3 | EWS remote desktop without a password; `engineer` has full sudo | High | **Partly fixed** | VNC password (CL-24), lost on container re-creation; full sudo remains |
| V4 | Firewall UI on every zone; default login printed on the page; **public session-signing key** | High | **Open** (password changed) | Password rotated (CL-10); key rotation not implemented (CL-23); maintenance-window fix (§3.8) |
| V5 | Default credentials on the PLC and HMI | High | **Fixed** | CL-10, verified by logins (CL-37); see V17 |
| V6 | HMI (L2) placed in the DMZ (L3.5) | Medium | Open | Move the HMI to an operations zone |
| V7 | Process data and set-points in clear text | Medium | Open (protocol) | Segmentation; monitoring |
| V8 | Flat ICS segment; field devices accept unauthenticated writes; PLC↔I/O invisible to the IDS | Medium | Open | SPAN/TAP and an ICS-zone sensor |
| V9 | Firewall code appends ICS → anywhere ACCEPT | Medium | **Fixed** | R3 logged DROP above it (CL-09) |
| V10 | Clear-text PLC admin (HTTP 8080); DNS forwarder open to both zones | Medium / Low | **Partly fixed** | PLC web reachable only from the ICS zone; still HTTP |
| V11 | Second, non-running program stored on the PLC | Low | Documented, kept | Remove only through a change entry |
| V12 | **OpenPLC stores the web password in plain text** (`openplc.db`, `Users.password`); login compares plain strings | Medium | Documented | Unique PLC password; PLC web restricted to the ICS zone; treat snapshots and volume backups as secret; check newer releases before upgrading |
| V13 | HMI MariaDB `root` usable via socket authentication by container root; listens on 127.0.0.1 only | Informational | Documented | Keep container root restricted |
| V14 | A third program file (`655326.st`) in the PLC's `st_files/`, not in the Programs table. It is a vendor default copied in at every start: an alternative version of the reactor program with a different I/O map (set-points at `%QW100–103`, mirrors at HR 1044–1053). Not active and not referenced. *Side result: the EWS build output is identical to the running program (SHA-256 `6f740158…`)* | Low | Documented, kept | If removed, also remove it from `st_files_default`, otherwise it returns on restart; change entry required |
| V15 | **No login lockout** or rate limit on any web login (OpenPLC, firewall UI, Scada-LTS); no `pam_faillock` on the VM | Medium | **Partly mitigated** | Long unique passwords; network restriction; `AUTH` watcher with burst alert ≥ 3 failures / 5 min (CL-35) |
| V16 | Firewall UI accepts passwords of 6 characters or more | Low | Procedural | 14+ character policy (§3.6) |
| V17 | The PLC image ships `openplc_default.db` with the vendor default login. If the PLC volume is re-created, the password **silently reverts** | Medium (after CL-10) | Documented | Re-check the PLC login after any volume re-creation |
| V18 | **OpenPLC web UI deadlock:** the web server holds a global lock while it waits, with no timeout, on the runtime control socket. One unread control connection hung every runtime page; 36 handler threads blocked; logins ended on an endless loading page. The process itself was unaffected | Medium (availability) | **Worked around** | Single stuck socket aborted, no restart (CL-33). Vendor fix needed: socket timeout, no lock held across blocking I/O. Watch for `CLOSE_WAIT` on :8080 |
| V19 | Firewall UI login page prints the vendor default login. The text is static and stays after the password change | Low (after CL-10) | Open (procedural) | Remove the hint from the template (vendor change); never screenshot this page |
| V20 | **Plant-health check blind to process values.** After a ~9 h host sleep the simulated reactor ran to its limits (3,200 kPa / 100 % level). The watcher reported "healthy" for about 1 h 50 min; a person noticed on the HMI about 90 minutes after onset | Medium | **Fixed** (band check) | Pressure/level band check in the watcher (CL-35); recovery procedure (CL-34); never suspend hosts that run plant or monitoring software |
| T1 | Temporary: GDM automatic login for the analyst VM user (CL-16) | – | **Closed** (CL-27) | – |
| T2 | Temporary: root automation service executing scripts from the shared folder (CL-02) | – | **Closed** (CL-28) | – |

## Operational findings outside the V-index

| Observation | Effect | Handling |
|---|---|---|
| Host suspend / VM saved state breaks the simulation. The field-device servers keep dead connections after a simulator restart, so values freeze | Process unreadable or frozen; misleading "healthy" status | Recovery sequence: restart the physics process, then replace the device servers, then restart the PLC if needed (CL-34, CL-40, [`demo/fix_device_servers.sh`](../demo/fix_device_servers.sh)) |
| Ubuntu kernel 7.0.0-44 shows a black screen in this VM | VM unusable after the update | GRUB default set to 7.0.0-31 (CL-46) |
| Admin-bridge addresses change on restart | Firewall UI address moves (172.18.0.4 ↔ .2) | Look up the address after each boot ([runbook](../lab/RUNBOOK_post_boot.md)) |
