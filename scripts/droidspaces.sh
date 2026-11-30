#!/usr/bin/env bash
# ===== Droidspaces: patch + pilih fragment (non-GKI / GKI) =====
DS_API_BASE="https://api.github.com/repos/ravindu644/Droidspaces-OSS/contents/Documentation/resources/kernel-patches"

# Baca VERSION.PATCHLEVEL dari Makefile kernel -> KV_MAJOR / KV_MINOR
read_kernel_version() {
  KV_MAJOR="$(sed -n 's/^VERSION *= *//p' "$KERNEL_DIR/Makefile" | head -n1)"
  KV_MINOR="$(sed -n 's/^PATCHLEVEL *= *//p' "$KERNEL_DIR/Makefile" | head -n1)"
  [ -n "$KV_MAJOR" ] && [ -n "$KV_MINOR" ] || die "Gagal membaca versi kernel dari Makefile"
}

# Tentukan mode: auto = GKI jika kernel >= 5.4, selain itu non-GKI
resolve_ds_mode() {
  DS_MODE_RESOLVED="${DS_MODE:-auto}"
  if [ "$DS_MODE_RESOLVED" = "auto" ]; then
    if [ "$KV_MAJOR" -gt 5 ] || { [ "$KV_MAJOR" -eq 5 ] && [ "$KV_MINOR" -ge 4 ]; }; then
      DS_MODE_RESOLVED="gki"
    else
      DS_MODE_RESOLVED="non-gki"
    fi
  fi
}

# Download + terapkan patch dari satu folder di repo Droidspaces
# $1 = subfolder, $2 = regex nama file (kosong = semua)
apply_ds_patches() {
  local sub="$1" filter="${2:-.}" tmp="$ROOT/ds-patches" name url applied=0 skipped=0
  local hdr=()
  [ -n "${GITHUB_TOKEN:-}" ] && hdr=(-H "Authorization: Bearer $GITHUB_TOKEN")
  mkdir -p "$tmp"

  if ! curl -fsSL "${hdr[@]}" "$DS_API_BASE/$sub" -o "$tmp/list.json"; then
    warn "Gagal mengambil daftar patch ($sub), dilewati"
    return
  fi

  python3 - "$tmp/list.json" "$filter" > "$tmp/urls.txt" <<'PY'
import json, re, sys
for f in json.load(open(sys.argv[1])):
    if f.get("type") == "file" and f["name"].endswith((".patch", ".diff")) \
       and re.search(sys.argv[2], f["name"]):
        print(f["name"], f["download_url"])
PY

  cd "$KERNEL_DIR"
  while read -r name url; do
    [ -n "$name" ] || continue
    curl -fsSL "$url" -o "$tmp/$name" || { warn "Gagal download $name"; continue; }
    if patch -p1 -N --dry-run -s < "$tmp/$name" >/dev/null 2>&1; then
      patch -p1 -N -s < "$tmp/$name"
      log "Patch diterapkan: $name"
      applied=$((applied+1))
    else
      warn "Patch dilewati (tidak cocok / sudah ada): $name"
      skipped=$((skipped+1))
    fi
  done < <(sort "$tmp/urls.txt")
  cd "$ROOT"

  log "Patch $sub: $applied diterapkan, $skipped dilewati"
  [ $((applied+skipped)) -eq 0 ] && warn "Tidak ada patch yang cocok di folder $sub"
  DS_APPLIED=$((DS_APPLIED+applied))
}

setup_droidspaces() {
  DS_APPLIED=0
  if [ "$ENABLE_DROIDSPACES" != "true" ]; then
    log "Droidspaces: dimatikan"
    return
  fi

  read_kernel_version
  resolve_ds_mode
  log "Droidspaces: kernel $KV_MAJOR.$KV_MINOR, mode $DS_MODE_RESOLVED"

  if [ "$DS_MODE_RESOLVED" = "gki" ]; then
    DS_FRAGMENT="$ROOT/configs/droidspaces-gki.config"
    DS_REQUIRED="SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE"

    if [ "$KV_MAJOR" -gt 6 ] || { [ "$KV_MAJOR" -eq 6 ] && [ "$KV_MINOR" -ge 12 ]; }; then
      apply_ds_patches "GKI/kernel-6.12"
    else
      # 001 = SYSVIPC kABI (wajib). 002 = POSIX_MQUEUE, hanya untuk kernel <= 5.10.
      # Kalau bootloop, ganti DS_GKI_PATCH ke prefix patch alternatif di folder yang sama.
      local pfx="${DS_GKI_PATCH:-001}"
      if [ "$KV_MAJOR" -lt 5 ] || { [ "$KV_MAJOR" -eq 5 ] && [ "$KV_MINOR" -le 10 ]; }; then
        pfx="$pfx|002"
      fi
      apply_ds_patches "GKI/below-kernel-6.12" "^($pfx)"
    fi

    [ "$DS_APPLIED" -eq 0 ] && die "Patch kABI GKI tidak ada yang terpasang; tanpa itu kernel akan bootloop"
  else
    DS_FRAGMENT="$ROOT/configs/droidspaces.config"
    DS_REQUIRED="NAMESPACES PID_NS UTS_NS IPC_NS SYSVIPC DEVTMPFS SECCOMP_FILTER CGROUPS NET_NS VETH BRIDGE"
    apply_ds_patches "non-GKI"
  fi
}
