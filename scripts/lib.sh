#!/usr/bin/env bash
# ===== Helper =====
log()  { echo -e "\033[1;32m>>\033[0m $*"; }
warn() { echo -e "\033[1;33m!!\033[0m $*"; }
die()  { echo -e "\033[1;31mxx\033[0m $*" >&2; exit 1; }
