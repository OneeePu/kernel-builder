#!/usr/bin/env bash
# ===== Konfigurasi utama =====
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Device
DEVICE="sapphire"
DEVICE_NFC="sapphiren"
DEVICE_LABEL="Redmi Note 13 4G NFC"
ARCH="arm64"

# Kernel
KERNEL_NAME="Oneeep-Xernel"
DEFCONFIG="${DEFCONFIG:-sapphire_defconfig}"
KERNEL_DIR="${KERNEL_DIR:-$ROOT/kernel}"
OUT="$KERNEL_DIR/out"

# Fitur tambahan (true/false)
ENABLE_KSU="${ENABLE_KSU:-true}"
ENABLE_SUSFS="${ENABLE_SUSFS:-true}"   # KernelSU Next fork pershoot @ dev-susfs
# LTO: none | thin | full  (ENABLE_THINLTO=true tetap didukung sebagai alias lama -> thin)
LTO_MODE="${LTO_MODE:-}"
if [ -z "$LTO_MODE" ]; then
  [ "${ENABLE_THINLTO:-true}" = "true" ] && LTO_MODE="thin" || LTO_MODE="none"
fi
case "$LTO_MODE" in none|thin|full) ;; *) echo "LTO_MODE tidak valid: $LTO_MODE (none|thin|full)" >&2; exit 1 ;; esac

ENABLE_BBG="${ENABLE_BBG:-true}"
ENABLE_DROIDSPACES="${ENABLE_DROIDSPACES:-true}"

# Baseband-guard (BBG)
BBG_SETUP_URL="https://github.com/vc-teahouse/Baseband-guard/raw/main/setup.sh"

# Droidspaces (patch diambil saat build; mode dideteksi dari versi kernel)
DS_MODE="${DS_MODE:-auto}"   # auto | non-gki | gki
DS_FRAGMENT="$ROOT/configs/droidspaces.config"

# KernelSU Next untuk GKI 5.15 (GKI 2.0)
KSU_REF="${KSU_REF:-dev}"          # default: dev (untuk build tanpa SUSFS; dengan SUSFS lihat KSU_SUSFS_REF)
KSU_SETUP_URL="https://raw.githubusercontent.com/KernelSU-Next/KernelSU-Next/next/kernel/setup.sh"
KSU_MODE="${KSU_MODE:-builtin}" # built-in; KSU requires KPROBES + EXT4_FS

# SUSFS sisi kernel: susfs4ksu (branch dipilih otomatis dari versi kernel)
SUSFS_REPO="${SUSFS_REPO:-https://gitlab.com/simonpunk/susfs4ksu.git}"
SUSFS_BRANCH="${SUSFS_BRANCH:-auto}"   # auto | nama branch susfs4ksu
SUSFS_DIR="$ROOT/susfs4ksu"
KSU_SUSFS_REPO="${KSU_SUSFS_REPO:-https://github.com/pershoot/KernelSU-Next}"
KSU_SUSFS_REF="${KSU_SUSFS_REF:-dev-susfs}"

# Toolchain
TC_DIR="$ROOT/toolchain"
CLANG_VER="${CLANG_VER:-06092026}"
CLANG_URL="${CLANG_URL:-https://github.com/Neutron-Toolchains/clang-build-catalogue/releases/download/${CLANG_VER}/neutron-clang-${CLANG_VER}.tar.zst}"

# AnyKernel3
AK3_REPO="https://github.com/osm0sis/AnyKernel3"
AK3_DIR="$ROOT/AnyKernel3"
AK3_TEMPLATE="$ROOT/anykernel/anykernel.sh"

# Output
ZIP_DIR="$ROOT/out_zip"
LOG="$ROOT/build.log"
JOBS="${JOBS:-$(nproc --all)}"
BUILD_TARGETS="${BUILD_TARGETS:-Image.gz}"   # ZIP hanya berisi Image/Image.gz; dtbs & modul tidak dibangun
DATE="$(TZ=Asia/Jakarta date +%Y%m%d-%H%M)"

# Timestamp build kernel (tampil di "Linux version ... #1 SMP PREEMPT ...") pakai WIB
export KBUILD_BUILD_TIMESTAMP="${KBUILD_BUILD_TIMESTAMP:-$(TZ=Asia/Jakarta LC_ALL=C date)}"
export KBUILD_BUILD_USER="Bool-X-sapphiren 🇲🇨"
export KBUILD_BUILD_HOST="Ubuntu-26.04"

# Cleanup controls
CLEAN_BUILD="${CLEAN_BUILD:-false}"       # true: hapus output build lama sebelum compile
CLEAN_CCACHE="${CLEAN_CCACHE:-false}"     # true: kosongkan ccache (build berikutnya lebih lambat)
CLEAN_OLD_ZIPS="${CLEAN_OLD_ZIPS:-true}"  # true: simpan hanya ZIP terbaru sesuai KEEP_ZIPS
KEEP_ZIPS="${KEEP_ZIPS:-3}"
