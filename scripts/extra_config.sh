#!/usr/bin/env bash
# ===== Config tambahan: KernelSU Next, BBG, Droidspaces, ThinLTO =====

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

    # Built-in mode: KSU ikut masuk ke Image/Image.gz, bukan file .ko terpisah.
    "$sc" --file "$cfg" -e KSU

    # Aktifkan hanya opsi yang memang dideklarasikan oleh source kernel.
    local sym
    for sym in KPROBES KRETPROBES KPROBE_EVENTS; do
      if grep -RqsE "^[[:space:]]*config[[:space:]]+${sym}([[:space:]]|$)" \
          "$KERNEL_DIR/arch" "$KERNEL_DIR/kernel" "$KERNEL_DIR/lib" "$KERNEL_DIR/init" 2>/dev/null; then
        "$sc" --file "$cfg" -e "$sym"
      fi
    done

    # Nama hook berbeda antarversi KernelSU Next; baca Kconfig yang benar.
    if grep -Eq '^[[:space:]]*config[[:space:]]+KSU_KPROBES_HOOK([[:space:]]|$)' "$ksu_kconfig"; then
      "$sc" --file "$cfg" -e KSU_KPROBES_HOOK
      KSU_HOOK_SYMBOL="KSU_KPROBES_HOOK"
    elif grep -Eq '^[[:space:]]*config[[:space:]]+KSU_KPROBE_HOOKS([[:space:]]|$)' "$ksu_kconfig"; then
      "$sc" --file "$cfg" -e KSU_KPROBE_HOOKS
      KSU_HOOK_SYMBOL="KSU_KPROBE_HOOKS"
    else
      die "Kconfig KernelSU tidak mendeklarasikan hook kprobe yang dikenali; periksa ref KernelSU Next"
    fi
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

  # --- ThinLTO ---
  if [ "$ENABLE_THINLTO" = "true" ]; then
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
  fi

  [ "$changed" = 1 ] && make "${MAKE_ARGS[@]}" olddefconfig

  # ===== Verifikasi =====
  # ===== Verifikasi =====
  if [ "$ENABLE_KSU" = "true" ]; then
    grep -q '^CONFIG_KSU=y' "$cfg" || die "CONFIG_KSU tidak aktif setelah olddefconfig"
    if [ -n "${KSU_HOOK_SYMBOL:-}" ]; then
      grep -q "^CONFIG_${KSU_HOOK_SYMBOL}=y" "$cfg" \
        || die "CONFIG_${KSU_HOOK_SYMBOL} tidak aktif. Periksa dependensi KPROBES/KRETPROBES/HAVE_SYSCALL_TRACEPOINTS pada kernel 5.15."
    fi
    log "KernelSU Next aktif sebagai built-in (GKI 5.15)"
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

  if [ "$ENABLE_THINLTO" = "true" ]; then
    if grep -qE "^CONFIG_(THINLTO|LTO_CLANG_THIN)=y" "$cfg"; then
      log "ThinLTO aktif"
    else
      warn "ThinLTO TIDAK aktif (opsi ditolak Kconfig). Build lanjut tanpa ThinLTO"
    fi
  fi
}
