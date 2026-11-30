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

  # --- KernelSU Next ---
  if [ "$ENABLE_KSU" = "true" ]; then
    log "Config: KernelSU Next (kprobe hooks)"
    # KernelSU Next legacy Kconfig memakai KSU_KPROBES_HOOK
    # (plural KPROBES), dengan dependensi KRETPROBES + KPROBES
    # + HAVE_SYSCALL_TRACEPOINTS pada kernel 5.10+.
    ksu_args=(-e KSU -e KPROBES -e KRETPROBES -e KPROBE_EVENTS -e KSU_KPROBES_HOOK)
    # HAVE_KPROBES exists only on some kernel trees; enable it when defined.
    if grep -RqsE '^[[:space:]]*config HAVE_KPROBES([[:space:]]|$)' \
        "$KERNEL_DIR/arch" "$KERNEL_DIR/kernel" "$KERNEL_DIR/drivers"; then
      ksu_args+=(-e HAVE_KPROBES)
    fi
    "$sc" --file "$cfg" "${ksu_args[@]}"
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
  if [ "$ENABLE_KSU" = "true" ]; then
    for opt in KSU KPROBES KRETPROBES KPROBE_EVENTS KSU_KPROBES_HOOK; do
      grep -q "^CONFIG_${opt}=y" "$cfg" || die "CONFIG_${opt} tidak aktif setelah olddefconfig. Periksa dependensi Kconfig, terutama HAVE_SYSCALL_TRACEPOINTS dan dukungan KPROBES arsitektur."
    done
    log "KernelSU Next aktif dengan KPROBES hook (legacy)"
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
