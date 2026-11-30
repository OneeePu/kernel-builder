#!/usr/bin/env bash
# ===== Integrasi KernelSU Next =====
# setup.sh diambil dari ref "next", sedangkan argumen "legacy"
# adalah ref driver KernelSU yang dipasang. Untuk kernel non-GKI 5.15
# gunakan legacy; "next" bukan argumen ref yang valid untuk setup.sh.
setup_ksu() {
  local ref="${KSU_BRANCH:-legacy}"

  if [ "$ENABLE_KSU" != "true" ]; then
    log "KernelSU Next: dimatikan"
    return 0
  fi

  case "$ref" in
    legacy|stable|dev|v[0-9]*)
      ;;
    auto)
      ref="legacy"
      ;;
    *)
      die "KSU_BRANCH harus legacy, stable, dev, atau tag versi (nilai: $ref)"
      ;;
  esac

  log "Integrasi KernelSU Next (driver ref: $ref)"
  cd "$KERNEL_DIR"

  # URL memakai branch next untuk mendapatkan setup.sh.
  # Argumen legacy memilih implementasi hook yang sesuai non-GKI.
  curl -fLSs --retry 3 "$KSU_SETUP_URL" | bash -s -- "$ref"

  [ -e drivers/kernelsu/Kconfig ] || die "Integrasi KernelSU Next gagal (drivers/kernelsu/Kconfig tidak ada)"
  [ -e drivers/kernelsu/Makefile ] || die "Integrasi KernelSU Next gagal (drivers/kernelsu/Makefile tidak ada)"

  cd "$ROOT"
  log "KernelSU Next source siap (driver ref: $ref)"
}
