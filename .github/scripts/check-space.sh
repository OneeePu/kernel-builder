#!/usr/bin/env bash
# Tampilkan ringkasan disk dan memori runner.
set -Eeuo pipefail
echo "== Disk =="
df -h / /mnt 2>/dev/null || df -h /
echo
echo "== Memori =="
free -h
