#!/usr/bin/env bash
# ===== Entry point =====
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
mkdir -p "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
source "$SCRIPT_DIR/scripts/lib.sh"
source "$SCRIPT_DIR/scripts/deps.sh"
source "$SCRIPT_DIR/scripts/cleanup.sh"
source "$SCRIPT_DIR/scripts/toolchain.sh"
source "$SCRIPT_DIR/scripts/ksu.sh"
source "$SCRIPT_DIR/scripts/susfs.sh"
source "$SCRIPT_DIR/scripts/bbg.sh"
source "$SCRIPT_DIR/scripts/droidspaces.sh"
source "$SCRIPT_DIR/scripts/extra_config.sh"
source "$SCRIPT_DIR/scripts/compile.sh"
source "$SCRIPT_DIR/scripts/package.sh"

[ -d "$KERNEL_DIR" ] || die "KERNEL_DIR tidak ada: $KERNEL_DIR"

install_deps
cleanup_disk
setup_toolchain
setup_ksu
setup_susfs
setup_bbg
setup_droidspaces
compile_kernel
package_zip
