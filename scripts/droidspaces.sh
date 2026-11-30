#!/usr/bin/env bash
# ===== Droidspaces: patch kernel non-GKI =====
# Config option ada di configs/droidspaces.config (diterapkan di extra_config.sh)
setup_droidspaces() {
  if [ "$ENABLE_DROIDSPACES" != "true" ]; then
    log "Droidspaces: dimatikan"
    return
  fi
  log "Droidspaces: ambil patch non-GKI"

  local tmp="$ROOT/ds-patches" name url applied=0 skipped=0
  local hdr=()
  [ -n "${GITHUB_TOKEN:-}" ] && hdr=(-H "Authorization: Bearer $GITHUB_TOKEN")
  mkdir -p "$tmp"

  if ! curl -fsSL "${hdr[@]}" "$DS_PATCH_API" -o "$tmp/list.json"; then
    warn "Gagal mengambil daftar patch Droidspaces, patch dilewati"
    return
  fi

  python3 - "$tmp/list.json" > "$tmp/urls.txt" <<'PY'
import json, sys
for f in json.load(open(sys.argv[1])):
    if f.get("type") == "file" and f["name"].endswith((".patch", ".diff")):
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

  log "Droidspaces patch: $applied diterapkan, $skipped dilewati"
  [ $((applied+skipped)) -eq 0 ] && warn "Tidak ada file patch ditemukan di folder non-GKI"
  cd "$ROOT"
}
