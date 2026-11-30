### AnyKernel3 install script
## Redmi Note 13 4G (sapphire / sapphiren)
## Boot image header v4 pada device ini tidak memiliki ramdisk (RAMDISK_SZ=0).
## Karena itu gunakan split_boot + flash_boot; jangan unpack/repack ramdisk.

properties() { '
kernel.string=LineageKernel for Redmi Note 13 4G
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=sapphire
device.name2=sapphiren
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

# Target partisi boot aktif (boot_a / boot_b).
BLOCK=boot;
IS_SLOT_DEVICE=auto;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# Import fungsi AnyKernel3.
. tools/ak3-core.sh;

# Boot image header v4 tanpa ramdisk:
# split_boot hanya mengekstrak komponen image, tidak membongkar ramdisk.
# flash_boot mengganti kernel sambil mempertahankan komponen boot lainnya.
split_boot;
flash_boot;
