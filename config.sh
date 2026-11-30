#!/usr/bin/env bash
# ===== Konfigurasi utama =====
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Device
DEVICE="sapphire"
DEVICE_NFC="sapphiren"
DEVICE_LABEL="Redmi Note 13 4G"
ARCH="arm64"

# Kernel
KERNEL_NAME="LineageKernel"
DEFCONFIG="${DEFCONFIG:-sapphire_defconfig}"
KERNEL_DIR="${KERNEL_DIR:-$ROOT/kernel}"
OUT="$KERNEL_DIR/out"

# Toolchain
TC_DIR="$ROOT/toolchain"
ANTMAN_URL="https://raw.githubusercontent.com/Neutron-Toolchains/antman/main/antman"

# AnyKernel3
AK3_REPO="https://github.com/osm0sis/AnyKernel3"
AK3_DIR="$ROOT/AnyKernel3"
AK3_TEMPLATE="$ROOT/anykernel/anykernel.sh"

# Output
ZIP_DIR="$ROOT/out_zip"
LOG="$ROOT/build.log"
JOBS="$(nproc --all)"
DATE="$(date +%Y%m%d-%H%M)"
