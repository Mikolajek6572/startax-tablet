#!/bin/bash
# Buduje jadro Halium dla TB-X606X (config row_call + opcje halium) i boot.img z ramdiskiem z portu UBports.
set -eo pipefail
W=/root/x606
WIN=/mnt/c/Users/mikol/SartaXTablet/kernel
K=$W/kernel
OUT=$W/KERNEL_OBJ
cp $WIN/achilles6_row_call_halium_defconfig $K/arch/arm64/configs/
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-android- CROSS_COMPILE_ARM32=arm-linux-androideabi- CLANG_TRIPLE=aarch64-linux-gnu-
export PATH=$W/clang/bin:$W/aarch64-linux-android-4.9/bin:$W/arm-linux-androideabi-4.9/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd $K
mkdir -p $OUT
make O=$OUT achilles6_row_call_halium_defconfig
make O=$OUT CC=clang HOSTCFLAGS="-fcommon -w" -j$(nproc) 2>&1 | grep -E "error|Error|warning: (.*)undefined" | head -40 || true; test -f $OUT/arch/arm64/boot/Image.gz-dtb
ls -la $OUT/arch/arm64/boot/
mkbootimg --kernel $OUT/arch/arm64/boot/Image.gz-dtb --ramdisk $WIN/ramdisk.img \
  --base 0x40000000 --kernel_offset 0x00080000 --ramdisk_offset 0x11b00000 \
  --second_offset 0x00f00000 --tags_offset 0x07880000 --pagesize 2048 \
  --cmdline "bootopt=64S3,32N2,64N2 buildvariant=userdebug systempart=/dev/disk/by-partlabel/system" \
  -o $WIN/boot-call.img
cp $OUT/.config $WIN/built.config
ls -la $WIN/boot-call.img
