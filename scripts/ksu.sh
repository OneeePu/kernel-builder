#!/usr/bin/env bash
# ===== Integrasi KernelSU Next =====
# Kernel 5.4+ gunakan branch next agar driver mengikuti Manager terbaru.
# Kernel lebih lama gunakan branch legacy sesuai panduan upstream.
setup_ksu() {
  local branch="${KSU_BRANCH:-auto}"

  if [ "$ENABLE_KSU" != "true" ]; then
    log "KernelSU Next: dimatikan"
    return 0
  fi

  if [ "$branch" = "auto" ]; then
    read_kernel_version
    if [ "$KV_MAJOR" -gt 5 ] || { [ "$KV_MAJOR" -eq 5 ] && [ "$KV_MINOR" -ge 4 ]; }; then
      branch="next"
    else
      branch="legacy"
    fi
  fi

  case "$branch" in
    next|legacy) ;;
    *)
      die "KSU_BRANCH harus auto, next, atau legacy (nilai: $branch)"
      ;;
  esac

  log "Integrasi KernelSU Next (ref: $branch)"
  cd "$KERNEL_DIR"

  # -f: hentikan build jika download/setup gagal; pipefail aktif dari build.sh.
  curl -fLSs --retry 3 "$KSU_SETUP_URL" | bash -s -- "$branch"

  [ -e drivers/kernelsu/Kconfig ] || die "Integrasi KernelSU Next gagal (drivers/kernelsu/Kconfig tidak ada)"
  [ -e drivers/kernelsu/Makefile ] || die "Integrasi KernelSU Next gagal (drivers/kernelsu/Makefile tidak ada)"

  cd "$ROOT"
  log "KernelSU Next source siap (ref: $branch)"
  return 0
}
