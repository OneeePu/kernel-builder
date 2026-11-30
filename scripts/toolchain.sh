#!/usr/bin/env bash
# ===== Setup toolchain (Neutron Clang) =====
setup_toolchain() {
  if [ ! -x "$TC_DIR/bin/clang" ]; then
    log "Download Neutron Clang..."
    mkdir -p "$TC_DIR"
    ( cd "$TC_DIR" && bash <(curl -s "$ANTMAN_URL") -S )
  fi
  export PATH="$TC_DIR/bin:$PATH"
  clang --version | head -n1

  export CCACHE_DIR="${CCACHE_DIR:-$HOME/.ccache}"
  ccache -M 5G || true
}
