#!/usr/bin/env bash
# Atur kernel runner agar swap dipakai efektif saat build/link besar.
set -Eeuo pipefail

sudo sysctl -w vm.swappiness=100
sudo sysctl -w vm.vfs_cache_pressure=50
sudo sysctl -w vm.page-cluster=0
sudo sysctl -w vm.overcommit_memory=1

echo
echo "swappiness=$(cat /proc/sys/vm/swappiness)"
echo "vfs_cache_pressure=$(cat /proc/sys/vm/vfs_cache_pressure)"
echo "page-cluster=$(cat /proc/sys/vm/page-cluster)"
echo "overcommit_memory=$(cat /proc/sys/vm/overcommit_memory)"
free -h
