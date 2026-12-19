### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers
## minatok20 for Xiaomi Pad 5 (nabu), BlueOS / LineageOS 24.0

### AnyKernel setup
# global properties
properties() { '
kernel.string=BlueOS SukiSU-Nova kernel for Xiaomi Pad 5 (nabu)
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=nabu
device.name2=
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
# boot shell variables
BLOCK=boot;
IS_SLOT_DEVICE=auto;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install: replace kernel (Image) only, keep the stock ramdisk untouched
split_boot;
flash_boot;

## vendor_boot install
# inject our dtb into vendor_boot: touch and other board nodes live in the DTB,
# without it the device boots with no touch
BLOCK=vendor_boot;
IS_SLOT_DEVICE=auto;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

reset_ak;

split_boot;
flash_boot;
## end vendor_boot install

# dtbo (built from the same kernel source)
flash_generic dtbo;
## end boot install
