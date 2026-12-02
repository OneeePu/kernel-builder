#!/usr/bin/env bash
# Buat swapfile berukuran SWAP_GB (default 14) di root filesystem.
# Link ThinLTO/Full LTO butuh memori besar, jadi swap lama diganti dengan yang baru.
set -Eeuo pipefail

SWAP_GB="${SWAP_GB:-14}"
SWAP_FILE="${SWAP_FILE:-/swapfile}"

sudo swapoff -a || true
sudo rm -f /mnt/swapfile "$SWAP_FILE"

if ! sudo fallocate -l "${SWAP_GB}G" "$SWAP_FILE"; then
  echo "fallocate gagal, coba dd..."
  sudo dd if=/dev/zero of="$SWAP_FILE" bs=1M count=$((SWAP_GB * 1024)) status=none
fi
sudo chmod 600 "$SWAP_FILE"
sudo mkswap "$SWAP_FILE" >/dev/null
sudo swapon "$SWAP_FILE"

echo "Swap aktif: ${SWAP_GB}G di $SWAP_FILE"
swapon --show
free -h
