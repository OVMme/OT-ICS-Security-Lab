# GRFICS-Lab post-boot runbook (verified 2026-11-17)

1. **Log in** as the VM user. The credential is held by the lab owner and is never written down.
2. **Check the network.** If `ip -br addr show enp0s3` shows no 10.0.2.x address, NetworkManager's DHCP got stuck while Docker created `enp0s3.90/.95`. This was seen after the first reboot. Fix:
   ```bash
   sudo nmcli dev disconnect enp0s3 && sudo nmcli dev connect enp0s3
   ```
3. **Start the plant.** Only the router restarts automatically.
   ```bash
   cd ~/grfics && docker compose up -d simulation plc hmi ews router
   ```
4. **Check the containers:** `docker compose ps` should show 5 × "healthy".
5. **Find the firewall UI address.** Admin bridge IPs are assigned at start-up and **change between restarts** (observed 172.18.0.4 on first start, 172.18.0.2 after a reboot):
   ```bash
   docker inspect -f '{{(index .NetworkSettings.Networks "grfics_a-grfics-admin").IPAddress}}' router
   ```
   Then open `http://<ip>:5000`.
6. **Run the read-only pre-flight:** `bash /media/sf_otlab/demo/demo_S4.sh --check`.
   - If containers are down, it offers to start them.
   - If the PLC runtime is stopped or the field-device servers are stale, re-run it with `--fix-plant`.
