#!/usr/bin/env bash
# ===== Install dependencies build kernel =====
install_deps() {
  local pkgs=(
    bc bison flex libssl-dev libelf-dev cpio zip unzip git curl wget
    python3 ccache gawk patch aria2 lz4 xz-utils make zstd dwarves
    gcc-aarch64-linux-gnu gcc-arm-linux-gnueabi
  )
  log "Install dependencies (${#pkgs[@]} paket)"
  if command -v sudo >/dev/null 2>&1 && [ "$(id -u)" -ne 0 ]; then
    sudo apt-get update -qq
    sudo apt-get install -y -qq --no-install-recommends "${pkgs[@]}"
  else
    apt-get update -qq
    apt-get install -y -qq --no-install-recommends "${pkgs[@]}"
  fi
  return 0
}
