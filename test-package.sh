#!/usr/bin/env bash
# Offline smoke test: both accepted kernel image names, no DTB/DTBO.
set -Eeuo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/kernel/out/arch/arm64/boot" "$TMP/out_zip"
BOOT="$TMP/kernel/out/arch/arm64/boot"
export ROOT="$TMP" KERNEL_DIR="$TMP/kernel" OUT="$TMP/kernel/out" ARCH=arm64
export AK3_DIR="$TMP/AnyKernel3" AK3_REPO=fixture ZIP_DIR="$TMP/out_zip"
export AK3_TEMPLATE="$TMP/anykernel.sh" KERNEL_NAME=TestKernel DEVICE=sapphire
export DEVICE_LABEL='Redmi Note 13 4G' DATE=20261201-0200
cat > "$AK3_TEMPLATE" <<'AK'
properties() { 'kernel.string=Test'; }
BLOCK=boot;
split_boot;
flash_boot;
AK
log() { printf '[test] %s\n' "$*"; }
die() { echo "FAIL: $*" >&2; exit 1; }
find_image() {
  [[ -s "$OUT/arch/arm64/boot/Image.gz" ]] && { printf '%s\n' "$OUT/arch/arm64/boot/Image.gz"; return; }
  [[ -s "$OUT/arch/arm64/boot/Image" ]] && { printf '%s\n' "$OUT/arch/arm64/boot/Image"; return; }
  die "Image missing"
}
git() {
  if [[ "$1" == clone ]]; then
    mkdir -p "$AK3_DIR/META-INF/com/google/android" "$AK3_DIR/tools"
    printf '#!/bin/sh\n' > "$AK3_DIR/META-INF/com/google/android/update-binary"
    printf '# updater\n' > "$AK3_DIR/META-INF/com/google/android/updater-script"
    printf '# core\n' > "$AK3_DIR/tools/ak3-core.sh"
    # Simulate optional DTB files that may exist in a vendor AnyKernel tree.
    printf 'dummy dtb' > "$AK3_DIR/dtb"
    printf 'dummy dtbo' > "$AK3_DIR/dtbo.img"
    printf 'dummy dtb' > "$AK3_DIR/test.dtb"
  else command git "$@"; fi
}
source "$SCRIPT_DIR/package.sh"

for image_name in Image.gz Image; do
  rm -f "$BOOT/Image.gz" "$BOOT/Image"
  printf 'fake-kernel-%s\n' "$image_name" > "$BOOT/$image_name"
  DATE="20261201-0200-$image_name"
  package_zip
  python3 - "$ZIP_DIR/TestKernel-sapphire-$DATE.zip" "$image_name" <<'PY'
import sys, zipfile
z=zipfile.ZipFile(sys.argv[1]); names=set(z.namelist()); expected=sys.argv[2]
assert expected in names, f'{expected} missing'
assert not any(n.rsplit('/',1)[-1] in ('Image','Image.gz','Image.gz-dtb','dtb','dtbo.img') and n.rsplit('/',1)[-1] != expected for n in names)
assert not any(n.endswith('.dtb') for n in names)
print(f'PASS: {expected} included; DTB/DTBO excluded')
PY
done
