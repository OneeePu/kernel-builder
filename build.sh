#!/usr/bin/env bash
# ===== Entry point =====
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
source "$SCRIPT_DIR/scripts/lib.sh"
source "$SCRIPT_DIR/scripts/toolchain.sh"
source "$SCRIPT_DIR/scripts/compile.sh"
source "$SCRIPT_DIR/scripts/package.sh"

[ -d "$KERNEL_DIR" ] || die "KERNEL_DIR tidak ada: $KERNEL_DIR"

setup_toolchain
compile_kernel
package_zip
