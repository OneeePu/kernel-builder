#!/usr/bin/env bash
# ===== Config tambahan: KernelSU Next, SUSFS, BBG, Droidspaces, ThinLTO =====

# Terapkan file fragment berisi CONFIG_X=y/n/m ke .config
apply_fragment() {
  local file="$1" line key val args=()
  while IFS= read -r line; do
    line="${line%%#*}"
    line="${line//[[:space:]]/}"
    [[ "$line" =~ ^CONFIG_([A-Za-z0-9_]+)=(.*)$ ]] || continue
    key="${BASH_REMATCH[1]}"; val="${BASH_REMATCH[2]}"
    case "$val" in
      y) args+=(-e "$key") ;;
      n) args+=(-d "$key") ;;
      m) args+=(-m "$key") ;;
      *) args+=(--set-str "$key" "$val") ;;
    esac
  done < "$file"
  "$KERNEL_DIR/scripts/config" --file "$OUT/.config" "${args[@]}"
}

apply_extra_config() {
  local cfg="$OUT/.config"
  local sc="$KERNEL_DIR/scripts/config"
  local arch_kconfig="$KERNEL_DIR/arch/Kconfig"
  local changed=0 cur

  # --- KernelSU Next: GKI 2.0 / 5.15 ---
  if [ "$ENABLE_KSU" = "true" ]; then
    log "Config: KernelSU Next (GKI 5.15, built-in image)"
    local ksu_kconfig="$KERNEL_DIR/drivers/kernelsu/Kconfig"
    [ -f "$ksu_kconfig" ] || ksu_kconfig="$KERNEL_DIR/common/drivers/kernelsu/Kconfig"
    [ -f "$ksu_kconfig" ] || die "Kconfig KernelSU Next tidak ditemukan"

    # Kconfig KernelSU Next tidak mendeklarasikan simbol hook lama.
    # KSU bergantung pada KPROBES dan EXT4_FS; jangan memaksakan
    # KSU_KPROBE_HOOKS/KSU_KPROBES_HOOK dari integrasi non-GKI.
    grep -Eq '^[[:space:]]*config[[:space:]]+KSU([[:space:]]|$)' "$ksu_kconfig" \
      || die "Simbol CONFIG_KSU tidak ditemukan pada Kconfig KernelSU Next"

    "$sc" --file "$cfg" -e KSU -e KPROBES -e EXT4_FS

    # KPROBE_EVENTS bukan dependensi wajib CONFIG_KSU upstream.
    # Aktifkan hanya jika tersedia; jangan jadikan syarat build.
    if grep -RqsE '^[[:space:]]*config[[:space:]]+KPROBE_EVENTS([[:space:]]|$)' \
        "$KERNEL_DIR/arch" "$KERNEL_DIR/kernel" "$KERNEL_DIR/lib" "$KERNEL_DIR/init" 2>/dev/null; then
      "$sc" --file "$cfg" -e KPROBE_EVENTS
    fi
    changed=1
  fi

  # --- SUSFS ---
  if [ "${ENABLE_SUSFS:-false}" = "true" ]; then
    log "Config: SUSFS"
    "$sc" --file "$cfg" -e KSU_SUSFS
    local ksu_kc="$KERNEL_DIR/drivers/kernelsu/Kconfig" opt
    [ -f "$ksu_kc" ] || ksu_kc="$KERNEL_DIR/common/drivers/kernelsu/Kconfig"
    # Sub-opsi hanya diaktifkan jika memang dideklarasikan oleh Kconfig versi ini.
    for opt in KSU_SUSFS_SUS_PATH KSU_SUSFS_SUS_MOUNT KSU_SUSFS_SUS_KSTAT \
               KSU_SUSFS_TRY_UMOUNT KSU_SUSFS_SPOOF_UNAME KSU_SUSFS_OPEN_REDIRECT \
               KSU_SUSFS_SUS_MAP; do
      if grep -Eqs "^[[:space:]]*config[[:space:]]+${opt}([[:space:]]|$)" "$ksu_kc"; then
        "$sc" --file "$cfg" -e "$opt"
      fi
    done
    changed=1
  fi

  # --- Baseband-guard ---
  if [ "$ENABLE_BBG" = "true" ]; then
    log "Config: Baseband-guard"
    "$sc" --file "$cfg" -e BBG
    cur="$(sed -n 's/^CONFIG_LSM="\(.*\)"$/\1/p' "$cfg")"
    if [ -n "$cur" ] && [[ ",$cur," != *",baseband_guard,"* ]]; then
      "$sc" --file "$cfg" --set-str LSM "$cur,baseband_guard"
    fi
    changed=1
  fi

  # --- Droidspaces ---
  if [ "$ENABLE_DROIDSPACES" = "true" ]; then
    log "Config: Droidspaces ($DS_MODE_RESOLVED)"
    apply_fragment "$DS_FRAGMENT"
    changed=1
  fi

  # --- LTO (none | thin | full) ---
  case "$LTO_MODE" in
    thin)
      if grep -q "LTO_CLANG_THIN" "$arch_kconfig" 2>/dev/null; then
        log "Config: ThinLTO (LTO_CLANG_THIN)"
        "$sc" --file "$cfg" -d LTO_NONE -d LTO_CLANG_FULL -e LTO_CLANG_THIN
        changed=1
      elif grep -q "config THINLTO" "$arch_kconfig" 2>/dev/null; then
        log "Config: ThinLTO (LTO_CLANG + THINLTO)"
        "$sc" --file "$cfg" -e LTO_CLANG -e THINLTO
        changed=1
      else
        warn "Kernel ini tidak punya opsi ThinLTO di arch/Kconfig, dilewati"
      fi
      ;;
    full)
      if grep -q "LTO_CLANG_FULL" "$arch_kconfig" 2>/dev/null; then
        log "Config: Full LTO (LTO_CLANG_FULL)"
        "$sc" --file "$cfg" -d LTO_NONE -d LTO_CLANG_THIN -e LTO_CLANG_FULL
        changed=1
      elif grep -q "config LTO_CLANG" "$arch_kconfig" 2>/dev/null; then
        log "Config: Full LTO (LTO_CLANG, THINLTO dimatikan)"
        "$sc" --file "$cfg" -e LTO_CLANG -d THINLTO
        changed=1
      else
        warn "Kernel ini tidak punya opsi LTO Clang di arch/Kconfig, dilewati"
      fi
      ;;
    none)
      log "Config: LTO dimatikan"
      if grep -q "LTO_NONE" "$arch_kconfig" 2>/dev/null; then
        "$sc" --file "$cfg" -e LTO_NONE -d LTO_CLANG_THIN -d LTO_CLANG_FULL
      else
        "$sc" --file "$cfg" -d LTO_CLANG -d THINLTO
      fi
      changed=1
      ;;
  esac

  [ "$changed" = 1 ] && make "${MAKE_ARGS[@]}" olddefconfig

  # ===== Verifikasi =====
  if [ "$ENABLE_KSU" = "true" ]; then
    grep -q '^CONFIG_KSU=y' "$cfg" || die "CONFIG_KSU tidak aktif setelah olddefconfig"
    grep -q '^CONFIG_KPROBES=y' "$cfg" || die "CONFIG_KPROBES tidak aktif; KernelSU Next memerlukannya"
    grep -q '^CONFIG_EXT4_FS=y' "$cfg" || die "CONFIG_EXT4_FS tidak aktif; KernelSU Next memerlukannya"
    log "KernelSU Next aktif sebagai built-in (GKI 5.15; KPROBES + EXT4_FS)"
  fi

  if [ "${ENABLE_SUSFS:-false}" = "true" ]; then
    grep -q '^CONFIG_KSU_SUSFS=y' "$cfg" || die "CONFIG_KSU_SUSFS tidak aktif setelah olddefconfig"
    log "SUSFS aktif"
  fi

  if [ "$ENABLE_BBG" = "true" ]; then
    grep -q "^CONFIG_BBG=y" "$cfg" || die "CONFIG_BBG tidak aktif (kernel tidak menerima opsi BBG)"
    grep -q '^CONFIG_LSM=.*baseband_guard' "$cfg" \
      || warn "baseband_guard belum ada di CONFIG_LSM, BBG mungkin tidak aktif saat boot"
    log "BBG aktif"
  fi

  if [ "$ENABLE_DROIDSPACES" = "true" ]; then
    local missing=() opt
    for opt in $DS_REQUIRED; do
      grep -q "^CONFIG_${opt}=y" "$cfg" || missing+=("$opt")
    done
    if [ ${#missing[@]} -eq 0 ]; then
      log "Droidspaces: semua opsi wajib aktif"
    else
      warn "Droidspaces: opsi wajib belum aktif: ${missing[*]}"
    fi
  fi

  case "$LTO_MODE" in
    thin)
      if grep -qE "^CONFIG_(THINLTO|LTO_CLANG_THIN)=y" "$cfg"; then
        log "ThinLTO aktif"
      else
        warn "ThinLTO TIDAK aktif (opsi ditolak Kconfig). Build lanjut tanpa ThinLTO"
      fi
      ;;
    full)
      if grep -qE "^CONFIG_LTO_CLANG_FULL=y" "$cfg" \
         || { grep -q "^CONFIG_LTO_CLANG=y" "$cfg" && ! grep -q "^CONFIG_THINLTO=y" "$cfg"; }; then
        log "Full LTO aktif"
      else
        warn "Full LTO TIDAK aktif (opsi ditolak Kconfig). Build lanjut tanpa Full LTO"
      fi
      ;;
    none)
      if grep -qE "^CONFIG_(LTO_CLANG_THIN|LTO_CLANG_FULL|THINLTO)=y" "$cfg"; then
        warn "LTO masih aktif padahal dimatikan"
      else
        log "LTO nonaktif"
      fi
      ;;
  esac
}
