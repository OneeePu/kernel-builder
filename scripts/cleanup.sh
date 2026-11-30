#!/usr/bin/env bash
# ===== Safe disk/build cleanup =====
# Tidak menghapus source kernel, toolchain, konfigurasi, atau ccache secara default.

cleanup_disk() {
  log "Pembersihan disk dimulai"

  # Hapus arsip download sementara yang diketahui.
  rm -f /tmp/clang.tar.zst
  rm -f "$ROOT"/.clang*.tmp "$ROOT"/.build*.tmp

  # Hapus output build kernel hanya jika diminta.
  # Toolchain dan ccache dipertahankan untuk mempercepat build berikutnya.
  if [ "${CLEAN_BUILD:-false}" = "true" ]; then
    if [ -n "${OUT:-}" ] && [ "$OUT" = "$KERNEL_DIR/out" ]; then
      log "Menghapus output build lama: $OUT"
      rm -rf -- "$OUT"
    else
      die "Path OUT tidak aman untuk dibersihkan: ${OUT:-kosong}"
    fi
  else
    log "Output build lama dipertahankan (CLEAN_BUILD=false)"
  fi

  # Batasi ukuran cache compiler tanpa menghapus seluruh cache.
  if command -v ccache >/dev/null 2>&1; then
    if [ "${CLEAN_CCACHE:-false}" = "true" ]; then
      log "Mengosongkan ccache sesuai CLEAN_CCACHE=true"
      ccache -C
    else
      ccache -M 5G >/dev/null 2>&1 || true
      ccache -c >/dev/null 2>&1 || true
      log "ccache dipertahankan, batas ukuran 5G"
    fi
  fi

  # Pertahankan hanya N ZIP terbaru, jangan menyentuh file lain.
  if [ "${CLEAN_OLD_ZIPS:-true}" = "true" ] && [ -d "$ZIP_DIR" ]; then
    local keep="${KEEP_ZIPS:-3}"
    [[ "$keep" =~ ^[0-9]+$ ]] || die "KEEP_ZIPS harus angka"
    mapfile -t old_zips < <(find "$ZIP_DIR" -maxdepth 1 -type f -name '*.zip' -printf '%T@ %p\n' | sort -rn | awk -v n="$keep" 'NR>n {sub(/^[^ ]+ /,""); print}')
    if [ "${#old_zips[@]}" -gt 0 ]; then
      log "Menghapus ${#old_zips[@]} ZIP lama (menyimpan $keep terbaru)"
      printf '%s\0' "${old_zips[@]}" | xargs -0 -r rm -f --
    fi
  fi

  # Bersihkan cache paket runner jika tersedia (aman untuk job CI).
  if command -v apt-get >/dev/null 2>&1 && [ -n "${GITHUB_ACTIONS:-}" ]; then
    sudo apt-get clean || true
    sudo rm -rf /var/lib/apt/lists/* || true
  fi

  log "Ringkasan penggunaan disk:"
  df -h "$ROOT" 2>/dev/null || df -h .
  log "Pembersihan selesai"
}
