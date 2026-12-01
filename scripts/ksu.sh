#!/usr/bin/env bash
# ===== KernelSU Next: GKI 2.0 / kernel 5.15 =====
setup_ksu() {
  local ref="${KSU_REF:-dev}"

  [ "${ENABLE_KSU:-true}" = "true" ] || {
    log "KernelSU Next: dimatikan"
    return 0
  }

  case "$ref" in
    latest|auto|stable|dev) ;;
    *)
      [[ "$ref" =~ ^[A-Za-z0-9._/-]+$ ]] || die "KSU_REF tidak valid: $ref"
      ;;
  esac

  # SUSFS memakai branch KernelSU Next yang sudah memuat integrasi SUSFS.
  if [ "${ENABLE_SUSFS:-false}" = "true" ] && [ "$ref" = "dev" ]; then
    ref="dev_susfs"
  fi

  log "Integrasi KernelSU Next (ref: $ref)"
  cd "$KERNEL_DIR"

  if [ "$ref" = "latest" ] || [ "$ref" = "auto" ]; then
    # Tanpa argumen = latest tagged version menurut setup.sh upstream.
    curl -fLSs --retry 3 "$KSU_SETUP_URL" | bash
  else
    curl -fLSs --retry 3 "$KSU_SETUP_URL" | bash -s -- "$ref"
  fi

  [ -e drivers/kernelsu/Kconfig ] || [ -e common/drivers/kernelsu/Kconfig ] \
    || die "Integrasi KernelSU Next gagal: Kconfig driver tidak ditemukan"
  [ -e drivers/kernelsu/Makefile ] || [ -e common/drivers/kernelsu/Makefile ] \
    || die "Integrasi KernelSU Next gagal: Makefile driver tidak ditemukan"

  cd "$ROOT"
  log "KernelSU Next source siap (ref: $ref)"
}
