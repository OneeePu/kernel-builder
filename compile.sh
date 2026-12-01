#!/usr/bin/env bash
# ===== Compile kernel =====
list_defconfigs() {
  ( cd "$KERNEL_DIR/arch/$ARCH/configs" && find . -type f -name "*defconfig*" | sed 's|^\./||' | sort )
}

# Menerima nama saja (sapphire_defconfig) atau path (vendor/sapphire_defconfig)
find_defconfig() {
  local dir="$KERNEL_DIR/arch/$ARCH/configs" f
  if [ -f "$dir/$DEFCONFIG" ]; then
    echo "$DEFCONFIG"; return
  fi
  f="$(find "$dir" -name "$(basename "$DEFCONFIG")" | head -n1)"
  if [ -z "$f" ]; then
    warn "'$DEFCONFIG' tidak ditemukan. Defconfig yang tersedia:" >&2
    list_defconfigs | head -80 >&2
    die "Pilih salah satu nama di atas lalu jalankan ulang"
  fi
  echo "${f#$dir/}"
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
  apply_extra_config

  log "Target: $BUILD_TARGETS, jobs: $JOBS"
  free -h
  # Heartbeat tiap 5 menit: tampilkan memori/swap supaya terlihat jika build tertahan atau kehabisan memori.
  ( while sleep 300 >/dev/null 2>&1; do echo "[monitor] $(date +%H:%M:%S) $(free -m | awk '/^Mem:/{print "RAM terpakai "$3"/"$2" MB"} /^Swap:/{print ", swap "$3"/"$2" MB"}' | tr -d '\n')"; done ) &
  MONITOR_PID=$!
  trap 'kill "$MONITOR_PID" 2>/dev/null || true' EXIT
  start=$(date +%s)
  # shellcheck disable=SC2086
  make -j"$JOBS" "${MAKE_ARGS[@]}" $BUILD_TARGETS </dev/null
  end=$(date +%s)
  kill "$MONITOR_PID" 2>/dev/null || true
  log "Build selesai: $((end-start)) detik"
  cd "$ROOT"
}

find_image() {
  local boot="$OUT/arch/$ARCH/boot"
  # Prefer compressed Image.gz; accept plain Image as fallback.
  [ -s "$boot/Image.gz" ] && { echo "$boot/Image.gz"; return; }
  [ -s "$boot/Image" ] && { echo "$boot/Image"; return; }
  die "Image.gz maupun Image tidak ditemukan atau kosong di $boot"
}
