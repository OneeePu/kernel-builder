#!/usr/bin/env bash
# ===== Integrasi KernelSU Next =====
setup_ksu() {
  if [ "$ENABLE_KSU" != "true" ]; then
    log "KernelSU Next: dimatikan"
    return
  fi
  log "Integrasi KernelSU Next (branch: $KSU_BRANCH)"
  cd "$KERNEL_DIR"
  curl -LSs "$KSU_SETUP_URL" | bash -s "$KSU_BRANCH"
  [ -e drivers/kernelsu ] || die "Integrasi KernelSU Next gagal (drivers/kernelsu tidak ada)"
  cd "$ROOT"
}
