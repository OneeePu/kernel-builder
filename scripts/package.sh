#!/usr/bin/env bash
# ===== Package ke AnyKernel3 =====
package_zip() {
  local image boot dtb_dir zip_name
  image="$(find_image)"
  boot="$OUT/arch/$ARCH/boot"
  log "Image: $image"

  rm -rf "$AK3_DIR"
  git clone --depth=1 "$AK3_REPO" "$AK3_DIR"
  cp "$image" "$AK3_DIR/"

  # DTB (hanya jika Image belum berisi dtb)
  dtb_dir="$boot/dts/vendor/qcom"
  [ -d "$dtb_dir" ] || dtb_dir="$boot/dts/qcom"
  if [ "$(basename "$image")" != "Image.gz-dtb" ] && ls "$dtb_dir"/*.dtb >/dev/null 2>&1; then
    cat "$dtb_dir"/*.dtb > "$AK3_DIR/dtb"
  fi
  [ -f "$boot/dtbo.img" ] && cp "$boot/dtbo.img" "$AK3_DIR/"

  # anykernel.sh khusus device
  cp "$AK3_TEMPLATE" "$AK3_DIR/anykernel.sh"
  sed -i "s|^kernel.string=.*|kernel.string=$KERNEL_NAME for $DEVICE_LABEL ($DATE)|" "$AK3_DIR/anykernel.sh"

  mkdir -p "$ZIP_DIR"
  zip_name="${KERNEL_NAME}-${DEVICE}-${DATE}.zip"
  ( cd "$AK3_DIR" && zip -r9 "$ZIP_DIR/$zip_name" . -x ".git*" "README.md" "*.zip" )
  verify_zip "$ZIP_DIR/$zip_name"
  log "Selesai: $ZIP_DIR/$zip_name"
}

# Pastikan zip benar-benar flashable (struktur AnyKernel3 ada di root zip)
verify_zip() {
  python3 - "$1" <<'PYV'
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
names = set(z.namelist())
need = [
    "META-INF/com/google/android/update-binary",
    "META-INF/com/google/android/updater-script",
    "anykernel.sh",
    "tools/ak3-core.sh",
]
missing = [n for n in need if n not in names]
if not any(n in names for n in ("Image", "Image.gz", "Image.gz-dtb")):
    missing.append("Image / Image.gz / Image.gz-dtb")
if missing:
    print("xx Zip tidak valid, file hilang: " + ", ".join(missing))
    sys.exit(1)
print(">> Zip valid: struktur AnyKernel3 lengkap (%d file)" % len(names))
PYV
}
