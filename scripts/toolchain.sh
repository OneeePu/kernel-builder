#!/usr/bin/env bash
# ===== Setup toolchain: Neutron Clang (tarball langsung, versi dipin) =====

# $1 = URL, $2 = path tujuan. Pakai aria2c kalau ada, fallback ke curl.
download_file() {
  local url="$1" dest="$2"
  if command -v aria2c >/dev/null 2>&1; then
    aria2c -x16 -s16 -d "$(dirname "$dest")" -o "$(basename "$dest")" "$url"
  else
    curl -fL --retry 3 -o "$dest" "$url"
  fi
}

setup_toolchain() {
  local tarball="/tmp/clang.tar.zst" found

  if [ ! -x "$TC_DIR/bin/clang" ]; then
    log "Download Neutron Clang $CLANG_VER"
    mkdir -p "$TC_DIR"
    download_file "$CLANG_URL" "$tarball"
    zstd -d "$tarball" --stdout | tar -xf - -C "$TC_DIR"
    rm -f "$tarball"

    # Jika tarball punya folder induk, arahkan TC_DIR ke folder yang berisi bin/clang
    if [ ! -x "$TC_DIR/bin/clang" ]; then
      found="$(find "$TC_DIR" -maxdepth 3 -path '*/bin/clang' | head -n1)"
      if [ -z "$found" ]; then die "bin/clang tidak ditemukan setelah ekstrak"; fi
      TC_DIR="$(dirname "$(dirname "$found")")"
    fi
  fi

  export CLANG_DIR="$TC_DIR"
  export PATH="$CLANG_DIR/bin:$PATH"
  if [ -n "${GITHUB_ENV:-}" ]; then echo "CLANG_DIR=$CLANG_DIR" >> "$GITHUB_ENV"; fi
  log "Toolchain siap: $CLANG_DIR"
  clang --version | head -n1

  export CCACHE_DIR="${CCACHE_DIR:-$HOME/.ccache}"
  ccache -M 5G || true
  return 0
}
