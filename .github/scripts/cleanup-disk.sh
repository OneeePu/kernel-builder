#!/usr/bin/env bash
# Bebaskan ruang disk di runner GitHub Actions (ephemeral) dan siapkan swap.
# TIDAK menyentuh source kernel, toolchain, out_zip, atau ~/.ccache.
set -Eeuo pipefail

log() { printf '\n[DISK-CLEANUP] %s\n' "$*"; }

log "Disk sebelum pembersihan:"
df -h /

REMOVE_PATHS=(
  /usr/share/dotnet
  /opt/ghc
  /usr/local/lib/android
  /usr/local/share/boost
  /usr/share/swift
  /usr/local/.ghcup
  /usr/local/share/powershell
  /opt/hostedtoolcache/CodeQL
)
for path in "${REMOVE_PATHS[@]}"; do
  if [[ -e "$path" ]]; then
    log "Hapus: $path"
    sudo rm -rf -- "$path"
  fi
done

if command -v docker >/dev/null 2>&1; then
  sudo docker image prune -af || true
  sudo docker builder prune -af || true
fi
sudo apt-get clean || true

# Swap: link ThinLTO/Full LTO butuh memori besar. Jangan matikan swap; tambah jika kurang.
log "Memori sebelum: $(free -m | awk '/^Mem:/{print $2" MB RAM"}'), $(free -m | awk '/^Swap:/{print $2" MB swap"}')"
SWAP_MB="$(free -m | awk '/^Swap:/{print $2}')"
if [[ "${SWAP_MB:-0}" -lt 8000 ]]; then
  sudo swapoff -a || true
  sudo rm -f /mnt/swapfile
  if sudo fallocate -l 10G /mnt/swapfile; then
    sudo chmod 600 /mnt/swapfile
    sudo mkswap /mnt/swapfile >/dev/null
    sudo swapon /mnt/swapfile
  else
    log "fallocate swap gagal, lanjut tanpa swap tambahan"
  fi
fi
free -h

log "Disk setelah pembersihan:"
df -h /
log "Selesai"
