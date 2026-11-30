#!/usr/bin/env bash
# ===== Integrasi KernelSU Next =====
# KSU_BRANCH=auto: kernel >= 5.4 pakai branch default repo, kernel lebih lama pakai "legacy"
setup_ksu() {
  local branch="${KSU_BRANCH:-auto}"
  if [ "$ENABLE_KSU" != "true" ]; then
    log "KernelSU Next: dimatikan"
    return 0
  fi

  if [ "$branch" = "auto" ]; then
    read_kernel_version
    if [ "$KV_MAJOR" -gt 5 ] || { [ "$KV_MAJOR" -eq 5 ] && [ "$KV_MINOR" -ge 4 ]; }; then
      branch=""
    else
      branch="legacy"
    fi
  fi

  log "Integrasi KernelSU Next (branch: ${branch:-default})"
  cd "$KERNEL_DIR"
  if [ -n "$branch" ]; then
    curl -LSs "$KSU_SETUP_URL" | bash -s "$branch"
  else
    curl -LSs "$KSU_SETUP_URL" | bash -s
  fi
  [ -e drivers/kernelsu ] || die "Integrasi KernelSU Next gagal (drivers/kernelsu tidak ada)"
  cd "$ROOT"
  return 0
}
