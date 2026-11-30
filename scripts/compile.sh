#!/usr/bin/env bash
# ===== Compile kernel =====
find_defconfig() {
  local f
  f="$(find "$KERNEL_DIR/arch/$ARCH/configs" -name "$DEFCONFIG" | head -n1)"
  [ -z "$f" ] && die "$DEFCONFIG tidak ditemukan"
  echo "${f#$KERNEL_DIR/arch/$ARCH/configs/}"
}

compile_kernel() {
  local def_name start end
  def_name="$(find_defconfig)"
  log "Defconfig: $def_name"

  MAKE_ARGS=(
    O="$OUT" ARCH="$ARCH"
    CC="ccache clang" LLVM=1 LLVM_IAS=1
    CROSS_COMPILE=aarch64-linux-gnu-
    CROSS_COMPILE_ARM32=arm-linux-gnueabi-
    CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
  )

  cd "$KERNEL_DIR"
  mkdir -p "$OUT"
  make "${MAKE_ARGS[@]}" "$def_name"

  start=$(date +%s)
  make -j"$JOBS" "${MAKE_ARGS[@]}" 2>&1 | tee "$LOG"
  end=$(date +%s)
  log "Build selesai: $((end-start)) detik"
  cd "$ROOT"
}

find_image() {
  local boot="$OUT/arch/$ARCH/boot" f
  for f in Image.gz-dtb Image.gz Image; do
    [ -f "$boot/$f" ] && { echo "$boot/$f"; return; }
  done
  die "Image kernel tidak ditemukan"
}
