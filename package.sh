#!/usr/bin/env bash
# ===== Package ke AnyKernel3 =====
package_zip() {
  local image zip_name
  image="$(find_image)"
  case "$(basename "$image")" in
    Image|Image.gz) ;;
    *) die "Format image tidak didukung: $(basename "$image"). Hanya Image atau Image.gz yang boleh dipaketkan." ;;
  esac
  [ -s "$image" ] || die "Kernel image tidak ditemukan atau kosong: $image"
  log "Kernel image: $image"

  rm -rf "$AK3_DIR"
  git clone --depth=1 "$AK3_REPO" "$AK3_DIR"

  # Hanya Image atau Image.gz yang disalin; nama file dipertahankan.
  # DTB, DTBO, Image.gz-dtb, dan artefak lain tidak dimasukkan ke ZIP.
  # Bersihkan image/DTB bawaan AnyKernel3; file yang tidak ada tidak menjadi error.
  rm -f -- "$AK3_DIR/Image" "$AK3_DIR/Image.gz" "$AK3_DIR/Image.gz-dtb" \
    "$AK3_DIR/dtb" "$AK3_DIR/dtbo.img"
  find "$AK3_DIR" -maxdepth 1 -type f -name "*.dtb" -delete
  install -m 0644 "$image" "$AK3_DIR/$(basename "$image")"

  # anykernel.sh khusus device
  cp "$AK3_TEMPLATE" "$AK3_DIR/anykernel.sh"
  sed -i "s|^kernel.string=.*|kernel.string=$KERNEL_NAME for $DEVICE_LABEL ($DATE)|" "$AK3_DIR/anykernel.sh"

  # Device sapphire memakai boot header v4 tanpa ramdisk.
  # Pastikan installer menggunakan mode kernel-only (tanpa unpack ramdisk).
  grep -q '^split_boot;$' "$AK3_DIR/anykernel.sh" || die "AnyKernel harus memakai split_boot"
  grep -q '^flash_boot;$' "$AK3_DIR/anykernel.sh" || die "AnyKernel harus memakai flash_boot"
  if grep -Eq '^(dump_boot|write_boot);$' "$AK3_DIR/anykernel.sh"; then
    die "AnyKernel template masih mencoba unpack/repack ramdisk"
  fi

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
images = {n for n in names if n in ("Image", "Image.gz")}
if len(images) != 1:
    missing.append("tepat satu file Image atau Image.gz")
for n in names:
    base = n.rsplit("/", 1)[-1]
    if base in ("Image.gz-dtb", "dtb", "dtbo.img") or base.endswith(".dtb"):
        missing.append("file terlarang: " + n)
if missing:
    print("xx Zip tidak valid, file hilang: " + ", ".join(missing))
    sys.exit(1)
print(">> Zip valid: AnyKernel3 + Image atau Image.gz; DTB/DTBO tidak disertakan (%d file)" % len(names))
PYV
}
