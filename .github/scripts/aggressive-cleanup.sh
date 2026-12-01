#!/usr/bin/env bash
# Bebaskan ruang disk di runner GitHub Actions (ephemeral).
# TIDAK menyentuh source kernel, toolchain, out_zip, atau ~/.ccache.
set -Eeuo pipefail

log() { printf '\n[CLEANUP] %s\n' "$*"; }

REMOVE_PATHS=(
  /usr/share/dotnet
  /usr/local/lib/android
  /opt/ghc
  /usr/local/.ghcup
  /usr/local/share/boost
  /usr/local/share/powershell
  /usr/local/share/chromium
  /usr/local/lib/node_modules
  /usr/share/swift
  /usr/lib/jvm
  /opt/hostedtoolcache/CodeQL
  /opt/microsoft
  /opt/az
  /usr/share/miniconda
)
for path in "${REMOVE_PATHS[@]}"; do
  if [[ -e "$path" ]]; then
    log "Hapus: $path"
    sudo rm -rf -- "$path"
  fi
done

if command -v docker >/dev/null 2>&1; then
  log "Bersihkan Docker"
  sudo docker system prune -af --volumes || true
fi

log "Bersihkan apt"
sudo apt-get autoremove -y || true
sudo apt-get clean || true
sudo rm -rf /var/lib/apt/lists/* || true
