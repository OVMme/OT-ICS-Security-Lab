#!/usr/bin/env bash
# OTLAB lab build (CL-03) - run inside the Ubuntu VM as the normal user (uses sudo).
# Logs everything to ../logs/t1_setup_<timestamp>.log for evidence.
set -euo pipefail
OUT="$(cd "$(dirname "$0")/.." && pwd)/logs"; mkdir -p "$OUT"
LOG="$OUT/t1_setup_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1
echo "== $(date -Is) host: $(hostname) =="; lsb_release -ds; nproc; free -h; df -h /

echo "== 1.2b Docker (official convenience script) =="
if ! command -v docker >/dev/null; then
  curl -fsSL https://get.docker.com | sudo sh
fi
sudo usermod -aG docker "$USER"
sudo docker run --rm hello-world | grep "Hello from Docker!"
docker --version; docker compose version

echo "== 1.2c Download lab compose file =="
mkdir -p ~/grfics && cd ~/grfics
[ -f docker-compose.yml.orig ] || { curl -fsSLO https://raw.githubusercontent.com/Fortiphyd/GRFICSv3/main/docker-compose.yml; cp docker-compose.yml docker-compose.yml.orig; }
sha256sum docker-compose.yml.orig

echo "== 1.2d Interface name =="
ip route | grep default
NIC=$(ip route | awk '/^default/{print $5; exit}')
echo "Default NIC: $NIC"
sed "s/eth0/${NIC}/g" docker-compose.yml.orig > docker-compose.yml
diff docker-compose.yml.orig docker-compose.yml || true

echo "== 1.2e Pull plant images =="
sudo docker compose pull simulation plc hmi ews router
sudo docker images | grep fortiphyd
echo "== done $(date -Is) =="
