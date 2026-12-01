#!/usr/bin/env bash
# ===== KernelSU Next: GKI 2.0 / kernel 5.15 =====
# Cari branch KernelSU Next yang memuat SUSFS di remote.
# Hanya nama yang dikenal yang dipakai (branch *test* dsb tidak dipilih otomatis).
# Jika tidak ada, kembali ke "dev" dan SUSFS dipasang lewat patch (scripts/susfs.sh).
resolve_ksu_susfs_ref() {
  local repo="${KSU_REPO:-https://github.com/KernelSU-Next/KernelSU-Next}" heads cand
  if [ -n "${KSU_SUSFS_REF:-}" ]; then
    echo "$KSU_SUSFS_REF"; return
  fi
  heads="$(git ls-remote --heads "$repo" 2>/dev/null | sed 's|.*refs/heads/||')" || heads=""
  {
    echo "Branch yang ada di $repo:"
    echo "$heads" | sed 's/^/  - /'
  } >&2
  for cand in dev_susfs dev-susfs next-susfs-dev susfs-dev next-susfs susfs; do
    if grep -qx "$cand" <<<"$heads"; then
      echo "$cand"; return
    fi
  done
  echo "Tidak ada branch SUSFS yang dikenal; pakai 'dev' + patch SUSFS" >&2
  echo "dev"
}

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
  # Nama branch tidak dipatok: dicari langsung dari remote (atau paksa lewat KSU_SUSFS_REF).
  if [ "${ENABLE_SUSFS:-false}" = "true" ] && { [ "$ref" = "dev" ] || [ "$ref" = "latest" ]; }; then
    ref="$(resolve_ksu_susfs_ref)"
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
