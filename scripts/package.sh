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
  log "Selesai: $ZIP_DIR/$zip_name"
}
