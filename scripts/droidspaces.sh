#!/usr/bin/env bash
# ===== Droidspaces: patch + pilih fragment (non-GKI / GKI) =====
DS_API_BASE="https://api.github.com/repos/ravindu644/Droidspaces-OSS/contents/Documentation/resources/kernel-patches"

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
  return 0
}

# Download + terapkan patch dari satu folder di repo Droidspaces
# $1 = subfolder, $2 = regex nama file, $3 = "first" -> berhenti setelah 1 patch berhasil
#      (patch alternatif saling eksklusif, urutan dicoba: 6_7_8, 3_4_5, 1_2_3)
# Hasil: DS_LAST_APPLIED = jumlah patch yang diterapkan
apply_ds_patches() {
  local sub="$1" filter="${2:-.}" mode="${3:-all}"
  local tmp="$ROOT/ds-patches" name url applied=0 skipped=0 sorter="sort"
  local hdr=()
  DS_LAST_APPLIED=0
  if [ -n "${GITHUB_TOKEN:-}" ]; then hdr=(-H "Authorization: Bearer $GITHUB_TOKEN"); fi
  if [ "$mode" = "first" ]; then sorter="sort -r"; fi
  mkdir -p "$tmp"

  if ! curl -fsSL "${hdr[@]}" "$DS_API_BASE/$sub" -o "$tmp/list.json"; then
    warn "Gagal mengambil daftar patch ($sub), dilewati"
    return 0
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
      if [ "$mode" = "first" ]; then break; fi
    else
      warn "Patch dilewati (tidak cocok / sudah ada): $name"
      skipped=$((skipped+1))
    fi
  done < <($sorter "$tmp/urls.txt")
  cd "$ROOT"

  log "Patch $sub: $applied diterapkan, $skipped dilewati"
  if [ $((applied+skipped)) -eq 0 ]; then
    warn "Tidak ada patch yang cocok di folder $sub"
  fi
  DS_LAST_APPLIED=$applied
  return 0
}

setup_droidspaces() {
  if [ "$ENABLE_DROIDSPACES" != "true" ]; then
    log "Droidspaces: dimatikan"
    return 0
  fi

  read_kernel_version
  resolve_ds_mode
  log "Droidspaces: kernel $KV_MAJOR.$KV_MINOR, mode $DS_MODE_RESOLVED"

  if [ "$DS_MODE_RESOLVED" = "gki" ]; then
    DS_FRAGMENT="$ROOT/configs/droidspaces-gki.config"
    DS_REQUIRED="SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE"

    if [ "$KV_MAJOR" -gt 6 ] || { [ "$KV_MAJOR" -eq 6 ] && [ "$KV_MINOR" -ge 12 ]; }; then
      apply_ds_patches "GKI/kernel-6.12"
      if [ "$DS_LAST_APPLIED" -eq 0 ]; then die "Patch kABI GKI 6.12 tidak terpasang; kernel akan bootloop"; fi
    else
      # 001 = SYSVIPC kABI (wajib). Tiga varian (slot padding berbeda), cukup satu yang cocok.
      # Paksa varian tertentu: DS_GKI_PATCH="001.GKI-below-6.12-fix_sysvipc_kabi_3_4_5"
      apply_ds_patches "GKI/below-kernel-6.12" "^${DS_GKI_PATCH:-001}" first
      if [ "$DS_LAST_APPLIED" -eq 0 ]; then die "Patch kABI SYSVIPC tidak ada yang cocok; kernel akan bootloop"; fi
      # 002 = POSIX_MQUEUE, hanya untuk kernel <= 5.10
      if [ "$KV_MAJOR" -lt 5 ] || { [ "$KV_MAJOR" -eq 5 ] && [ "$KV_MINOR" -le 10 ]; }; then
        apply_ds_patches "GKI/below-kernel-6.12" "^002"
      fi
    fi
  else
    DS_FRAGMENT="$ROOT/configs/droidspaces.config"
    DS_REQUIRED="NAMESPACES PID_NS UTS_NS IPC_NS SYSVIPC DEVTMPFS SECCOMP_FILTER CGROUPS NET_NS VETH BRIDGE"
    apply_ds_patches "non-GKI"
  fi
  return 0
}
