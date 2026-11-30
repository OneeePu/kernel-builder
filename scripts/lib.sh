#!/usr/bin/env bash
# ===== Helper =====
log()  { echo -e "\033[1;32m>>\033[0m $*"; }
warn() { echo -e "\033[1;33m!!\033[0m $*"; }
die()  { echo -e "\033[1;31mxx\033[0m $*" >&2; exit 1; }

# Baca VERSION.PATCHLEVEL dari Makefile kernel -> KV_MAJOR / KV_MINOR
read_kernel_version() {
  KV_MAJOR="$(sed -n 's/^VERSION *= *//p' "$KERNEL_DIR/Makefile" | head -n1)"
  KV_MINOR="$(sed -n 's/^PATCHLEVEL *= *//p' "$KERNEL_DIR/Makefile" | head -n1)"
  if [ -z "$KV_MAJOR" ] || [ -z "$KV_MINOR" ]; then
    die "Gagal membaca versi kernel dari Makefile"
  fi
  return 0
}
