#!/usr/bin/env bash
# ===== KernelSU Next: GKI 2.0 / kernel 5.15 =====
# Cari branch KernelSU Next yang memuat SUSFS di remote.
resolve_ksu_susfs_ref() {
  local repo="${KSU_REPO:-https://github.com/KernelSU-Next/KernelSU-Next}" heads cand
  if [ -n "${KSU_SUSFS_REF:-}" ]; then
    echo "$KSU_SUSFS_REF"; return
  fi
  heads="$(git ls-remote --heads "$repo" 2>/dev/null | sed 's|.*refs/heads/||')" \
    || die "Gagal membaca daftar branch $repo"
  [ -n "$heads" ] || die "Daftar branch kosong: $repo"
  # Urutan prioritas: branch dev lebih dulu, lalu stable.
  for cand in dev_susfs dev-susfs next-susfs-dev susfs-dev next-susfs susfs; do
    if grep -qx "$cand" <<<"$heads"; then
      echo "$cand"; return
    fi
  done
  cand="$(grep -i susfs <<<"$heads" | head -n1 || true)"
  if [ -n "$cand" ]; then
    echo "$cand"; return
  fi
  echo "Branch yang ada di $repo:" >&2
  echo "$heads" | sed 's/^/  - /' >&2
  die "Tidak ada branch SUSFS di $repo. Isi KSU_SUSFS_REF (branch/fork) atau matikan SUSFS"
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

  # SUSFS: pastikan driver KSU yang diambil memang mendeklarasikan CONFIG_KSU_SUSFS.
  if [ "${ENABLE_SUSFS:-false}" = "true" ]; then
    local kc=drivers/kernelsu/Kconfig
    [ -e "$kc" ] || kc=common/drivers/kernelsu/Kconfig
    grep -Eqs '^[[:space:]]*config[[:space:]]+KSU_SUSFS([[:space:]]|$)' "$kc" \
      || die "Branch KernelSU Next '$ref' tidak punya simbol KSU_SUSFS. Pakai branch SUSFS lain via KSU_SUSFS_REF"
  fi

  cd "$ROOT"
  log "KernelSU Next source siap (ref: $ref)"
}
