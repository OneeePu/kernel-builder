apply_droidspaces_patches() {
  local ver pl list p f
  ver=$(sed -n 's/^VERSION = //p' "$KDIR/Makefile" | head -1)
  pl=$(sed -n 's/^PATCHLEVEL = //p' "$KDIR/Makefile" | head -1)
  ver=${ver:-0}; pl=${pl:-0}
  echo "Versi kernel: $ver.$pl"

  list="$DROIDSPACES_PATCHES"
  if [ -z "$list" ]; then
    if [ "$ver" -gt 6 ] || { [ "$ver" -eq 6 ] && [ "$pl" -ge 12 ]; }; then
      echo "Kernel >= 6.12 memakai patch lain. Isi DROIDSPACES_PATCH_BASE dan DROIDSPACES_PATCHES manual."
      exit 1
    fi
    list="001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch"
    if [ "$ver" -lt 5 ] || { [ "$ver" -eq 5 ] && [ "$pl" -le 10 ]; }; then
      list="$list 002.5.10_or_lower_use_android_abi_padding_for_posix_mqueue.patch"
    fi
  fi

  for p in $list; do
    f="$WORKDIR/$p"
    curl -fsSL "$DROIDSPACES_PATCH_BASE/$p" -o "$f" \
      || { echo "Gagal mengunduh patch: $DROIDSPACES_PATCH_BASE/$p"; exit 1; }
    if (cd "$KDIR" && patch -p1 -R --dry-run -s < "$f" > /dev/null 2>&1); then
      echo "Patch sudah terpasang, dilewati: $p"
    elif (cd "$KDIR" && patch -p1 --dry-run -s < "$f" > /dev/null 2>&1); then
      (cd "$KDIR" && patch -p1 < "$f")
      echo "Patch diterapkan: $p"
    else
      echo "Patch GAGAL diterapkan: $p"
      echo "Tanpa patch kABI, opsi IPC Droidspaces bisa membuat device bootloop."
      [ "$ALLOW_PATCH_FAIL" = "true" ] || exit 1
    fi
  done
}

setup_droidspaces() {
  [ "$ENABLE_DROIDSPACES" = "true" ] || return 0
  log "Droidspaces: patch kABI"
  apply_droidspaces_patches

  log "Droidspaces: ambil opsi kernel GKI"
  local md="$WORKDIR/droidspaces-kernel.md"
  DS_OPTS="$WORKDIR/droidspaces.opts"
  curl -fsSL "$DROIDSPACES_DOC_URL" -o "$md" \
    || { echo "Gagal mengunduh $DROIDSPACES_DOC_URL"; exit 1; }

  python3 - "$md" "$DS_OPTS" << 'PY'
import re, sys
md, out = sys.argv[1], sys.argv[2]
text = open(md, encoding="utf-8").read()
sec = re.search(r"^##\s+GKI kernels[^\n]*\n(.*?)(?=^##\s|\Z)", text, re.S | re.M)
if not sec:
    heads = re.findall(r"^#{1,3}\s+.*$", text, re.M)
    sys.exit("Bagian 'GKI kernels' tidak ditemukan. Heading yang ada:\n" + "\n".join(heads))
opts = []
for blk in re.finditer(r"```[a-zA-Z]*\n(.*?)```", sec.group(1), re.S):
    found = re.findall(r"^\s*(CONFIG_\w+)=(\S+)", blk.group(1), re.M)
    if found:
        opts = found
        break
if not opts:
    sys.exit("Blok opsi CONFIG_ di bagian GKI tidak ditemukan")
open(out, "w").write("".join("%s=%s\n" % o for o in opts))
print("Opsi Droidspaces (GKI): %d" % len(opts))
PY

  # Sesuai dokumentasi: edit defconfig GKI langsung, bukan fragment
  local dc="$KDIR/arch/arm64/configs/$DEFCONFIG" k v
  [ -f "$dc" ] || { echo "Defconfig tidak ditemukan: $dc"; exit 1; }
  while IFS='=' read -r k v; do
    bash "$KDIR/scripts/config" --file "$dc" --set-val "${k#CONFIG_}" "$v"
  done < "$DS_OPTS"
  echo "Defconfig diperbarui: $DEFCONFIG"
}

verify_droidspaces() {
  [ "$ENABLE_DROIDSPACES" = "true" ] || return 0
  log "Verifikasi opsi Droidspaces di .config"
  local line missing=0
  while IFS= read -r line; do
    grep -qx "$line" "$KDIR/out/.config" || { echo "TIDAK AKTIF: $line"; missing=1; }
  done < "$DS_OPTS"
  if [ "$missing" = 1 ]; then
    echo "PERINGATAN: sebagian opsi Droidspaces tidak aktif (dependensi tidak terpenuhi di kernel ini)."
  else
    echo "Semua opsi Droidspaces aktif."
  fi
}