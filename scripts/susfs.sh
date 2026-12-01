#!/usr/bin/env bash
# ===== SUSFS: patch kernel dari susfs4ksu (untuk KernelSU Next dev_susfs) =====

# Pilih branch susfs4ksu berdasarkan versi kernel (bisa dipaksa lewat SUSFS_BRANCH)
resolve_susfs_branch() {
  if [ "${SUSFS_BRANCH:-auto}" != "auto" ]; then
    echo "$SUSFS_BRANCH"; return
  fi
  case "$KV_MAJOR.$KV_MINOR" in
    4.9|4.14|4.19) echo "kernel-$KV_MAJOR.$KV_MINOR" ;;
    5.4)  echo "gki-android11-5.4" ;;
    5.10) echo "gki-android12-5.10" ;;
    5.15) echo "gki-android13-5.15" ;;
    6.1)  echo "gki-android14-6.1" ;;
    6.6)  echo "gki-android15-6.6" ;;
    *) die "Versi kernel $KV_MAJOR.$KV_MINOR tidak punya branch SUSFS bawaan; set SUSFS_BRANCH manual" ;;
  esac
}

setup_susfs() {
  if [ "${ENABLE_SUSFS:-false}" != "true" ]; then
    log "SUSFS: dimatikan"
    return 0
  fi
  [ "${ENABLE_KSU:-true}" = "true" ] || die "SUSFS membutuhkan KernelSU Next (ENABLE_KSU=true)"

  read_kernel_version
  local branch kp patch
  branch="$(resolve_susfs_branch)"
  log "Integrasi SUSFS (kernel $KV_MAJOR.$KV_MINOR, branch susfs4ksu: $branch)"

  rm -rf "$SUSFS_DIR"
  git clone --depth=1 -b "$branch" "$SUSFS_REPO" "$SUSFS_DIR" \
    || die "Gagal clone susfs4ksu branch $branch"
  kp="$SUSFS_DIR/kernel_patches"
  [ -d "$kp" ] || die "Folder kernel_patches tidak ada di susfs4ksu ($branch)"

  # File sumber SUSFS baru (fs/ dan include/linux/)
  [ -d "$kp/fs" ] && cp -rv "$kp/fs/." "$KERNEL_DIR/fs/"
  [ -d "$kp/include/linux" ] && cp -rv "$kp/include/linux/." "$KERNEL_DIR/include/linux/"

  # Patch hook di kernel (50_add_susfs_in_*.patch)
  patch="$(find "$kp" -maxdepth 1 -type f -name '50_add_susfs_in_*.patch' | head -n1)"
  [ -n "$patch" ] || die "Patch 50_add_susfs_in_*.patch tidak ditemukan"
  cd "$KERNEL_DIR"
  if patch -p1 -N --dry-run -s < "$patch" >/dev/null 2>&1; then
    patch -p1 -N -s < "$patch"
    log "Patch SUSFS diterapkan: $(basename "$patch")"
  else
    warn "Dry-run patch SUSFS gagal; coba terapkan dan tampilkan hasil reject:"
    patch -p1 -N < "$patch" || true
    find . -name '*.rej' | head -n 20
    die "Patch SUSFS tidak cocok dengan source kernel ini (perlu penyesuaian manual)"
  fi

  # Sisi KernelSU Next: jika branch yang dipakai belum punya SUSFS, patch dari susfs4ksu.
  local kc="drivers/kernelsu/Kconfig" ksu_dir kpatch
  [ -e "$kc" ] || kc="common/drivers/kernelsu/Kconfig"
  if ! grep -Eqs '^[[:space:]]*config[[:space:]]+KSU_SUSFS([[:space:]]|$)' "$kc"; then
    kpatch="$kp/10_enable_susfs_for_ksu.patch"
    [ -f "$kpatch" ] || die "KernelSU Next tanpa SUSFS dan $(basename "$kpatch") tidak ada di susfs4ksu"
    ksu_dir="$(readlink -f "$(dirname "$kc")")"
    # Symlink drivers/kernelsu -> <repo>/kernel; patch dijalankan dari root repo KernelSU Next.
    ksu_dir="$(cd "$ksu_dir/.." && pwd)"
    cd "$ksu_dir"
    if patch -p1 -N --dry-run -s < "$kpatch" >/dev/null 2>&1; then
      patch -p1 -N -s < "$kpatch"
      log "Patch SUSFS sisi KernelSU Next diterapkan: $(basename "$kpatch")"
    else
      warn "Dry-run patch KSU gagal:"
      patch -p1 -N --dry-run < "$kpatch" || true
      die "KernelSU Next ini tidak punya SUSFS dan patch susfs4ksu tidak cocok. Set KSU_SUSFS_REF ke branch/fork SUSFS, atau matikan SUSFS"
    fi
    cd "$KERNEL_DIR"
    grep -Eqs '^[[:space:]]*config[[:space:]]+KSU_SUSFS([[:space:]]|$)' "$kc" \
      || die "Setelah patch, simbol KSU_SUSFS tetap tidak ada di $kc"
  fi
  cd "$ROOT"
  return 0
}
