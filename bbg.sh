#!/usr/bin/env bash
# ===== Baseband-guard (LSM pelindung partisi baseband/boot) =====
setup_bbg() {
  if [ "$ENABLE_BBG" != "true" ]; then
    log "BBG: dimatikan"
    return
  fi
  log "Integrasi Baseband-guard"
  cd "$KERNEL_DIR"
  wget -qO- "$BBG_SETUP_URL" | bash

  grep -rqi "baseband" security/Kconfig security/Makefile \
    || die "Setup BBG gagal (tidak ada entri di security/Kconfig atau Makefile)"

  # Tambahkan baseband_guard ke default CONFIG_LSM (cara dari README BBG)
  sed -i '/^config LSM$/,/^help$/{ /^[[:space:]]*default/ { /baseband_guard/! s/selinux/selinux,baseband_guard/ } }' security/Kconfig
  cd "$ROOT"
  return 0
}
