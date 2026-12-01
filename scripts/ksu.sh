#!/usr/bin/env bash
# ===== KernelSU Next =====
# - Tanpa SUSFS : upstream KernelSU-Next (setup.sh resmi), ref dev
# - Dengan SUSFS: upstream tidak memuat SUSFS (dan susfs4ksu v2.x tidak lagi menyertakan
#                 patch sisi KSU), jadi dipakai fork yang sudah terintegrasi:
#                 pershoot/KernelSU-Next @ dev-susfs

# Pastikan branch ada di remote; kalau tidak, tampilkan daftar branch yang tersedia.
ksu_check_remote_ref() {
  local repo="$1" ref="$2" heads
  heads="$(git ls-remote --heads "$repo" 2>/dev/null | sed 's|.*refs/heads/||')" \
    || die "Gagal membaca branch dari $repo"
  if ! grep -qx "$ref" <<<"$heads"; then
    echo "Branch yang ada di $repo:" >&2
    echo "$heads" | sed 's/^/  - /' >&2
    die "Branch '$ref' tidak ada di $repo (ubah KSU_SUSFS_REF / KSU_SUSFS_REPO)"
  fi
}

# Pasang KernelSU Next dari repo/branch tertentu (sama seperti setup.sh upstream:
# clone, symlink drivers/kernelsu, tambah ke drivers/Makefile dan drivers/Kconfig).
ksu_manual_setup() {
  local repo="$1" ref="$2"
  cd "$KERNEL_DIR"
  [ -d drivers ] || die "Folder drivers/ tidak ada di $KERNEL_DIR"

  rm -rf KernelSU-Next
  git clone --depth=1 -b "$ref" "$repo" KernelSU-Next \
    || die "Gagal clone $repo ($ref)"
  [ -d KernelSU-Next/kernel ] || die "KernelSU-Next/kernel tidak ada di $repo ($ref)"

  rm -rf drivers/kernelsu
  ln -sfn ../KernelSU-Next/kernel drivers/kernelsu

  grep -q 'kernelsu' drivers/Makefile \
    || echo 'obj-$(CONFIG_KSU) += kernelsu/' >> drivers/Makefile

  if ! grep -q 'drivers/kernelsu/Kconfig' drivers/Kconfig; then
    tail -n1 drivers/Kconfig | grep -q '^endmenu' \
      || die "drivers/Kconfig tidak diakhiri 'endmenu'; tambah source Kconfig KSU secara manual"
    sed -i '$ i source "drivers/kernelsu/Kconfig"' drivers/Kconfig
  fi
  log "KernelSU Next terpasang dari $repo ($ref, commit $(git -C KernelSU-Next rev-parse --short HEAD))"
}

setup_ksu() {
  local ref="${KSU_REF:-dev}"

  [ "${ENABLE_KSU:-true}" = "true" ] || {
    log "KernelSU Next: dimatikan"
    return 0
  }

  case "$ref" in
    latest|auto|stable|dev) ;;
    *) [[ "$ref" =~ ^[A-Za-z0-9._/-]+$ ]] || die "KSU_REF tidak valid: $ref" ;;
  esac

  if [ "${ENABLE_SUSFS:-false}" = "true" ]; then
    local repo="${KSU_SUSFS_REPO:-https://github.com/pershoot/KernelSU-Next}"
    ref="${KSU_SUSFS_REF:-dev-susfs}"
    log "Integrasi KernelSU Next + SUSFS ($repo @ $ref)"
    ksu_check_remote_ref "$repo" "$ref"
    ksu_manual_setup "$repo" "$ref"
  else
    log "Integrasi KernelSU Next upstream (ref: $ref)"
    cd "$KERNEL_DIR"
    if [ "$ref" = "latest" ] || [ "$ref" = "auto" ]; then
      curl -fLSs --retry 3 "$KSU_SETUP_URL" | bash
    else
      curl -fLSs --retry 3 "$KSU_SETUP_URL" | bash -s -- "$ref"
    fi
  fi

  cd "$KERNEL_DIR"
  [ -e drivers/kernelsu/Kconfig ] || die "Integrasi KernelSU Next gagal: Kconfig driver tidak ditemukan"
  [ -e drivers/kernelsu/Makefile ] || die "Integrasi KernelSU Next gagal: Makefile driver tidak ditemukan"

  if [ "${ENABLE_SUSFS:-false}" = "true" ]; then
    grep -Eqs '^[[:space:]]*config[[:space:]]+KSU_SUSFS([[:space:]]|$)' drivers/kernelsu/Kconfig \
      || die "Kconfig KernelSU Next ($ref) tidak mendeklarasikan KSU_SUSFS"
  fi

  cd "$ROOT"
  log "KernelSU Next source siap (ref: $ref)"
}
