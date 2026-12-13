#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
workspace=$PWD/.build
kernel=${KERNEL_OUT:?Set KERNEL_OUT}/arch/arm64/boot
loader=${UNILOADER_DIR:?Set UNILOADER_DIR}
output=${1:-$workspace/boot}
image_name=${2:-boot-sm-t515.img}
tools=$workspace/mkbootimg
(cd "$tools" && sha256sum -c ../../boot/mkbootimg.sha256)
board_dtb=$kernel/dts/exynos/exynos7885-gta3xllte.dtb
board=${T515_BOOT_BOARD:?Set T515_BOOT_BOARD from the verified stock BOOT header}
[[ $board =~ ^[a-zA-Z0-9._-]{1,16}$ ]] || exit 2

for input in "$kernel/Image" "$board_dtb" "$output/initramfs.cpio.gz"; do
    test -s "$input"
done

install -m 0644 "$kernel/Image" "$loader/blob/Image"
install -m 0644 "$board_dtb" "$loader/blob/dtb"
install -m 0644 "$output/initramfs.cpio.gz" "$loader/blob/ramdisk"

make -C "$loader" ARCH=aarch64 LLVM=1 gta3xl_defconfig
make -C "$loader" ARCH=aarch64 LLVM=1 arch/aarch64/linker.lds
make -C "$loader" ARCH=aarch64 LLVM=1 -j 4

# These Android container fields match the stock SM-T515 BOOT header.
# uniLoader embeds the Linux Image, DTB and initramfs in the kernel field.
python3 "$tools/mkbootimg.py" --header_version 1 --pagesize 2048 \
    --base 0 --kernel_offset 0x10008000 --ramdisk_offset 0 \
    --second_offset 0 --tags_offset 0x10000100 --board "$board" \
    --os_version 11.0.0 --os_patch_level 2022-12 \
    --kernel "$loader/uniLoader" --output "$output/$image_name.partial"

boot_capacity=33554432
test "$(stat -c %s "$output/$image_name.partial")" -le "$boot_capacity"
# Cover the entire BOOT partition, including the location of the stock AVB footer.
truncate -s "$boot_capacity" "$output/$image_name.partial"
python3 "$tools/unpack_bootimg.py" --boot_img "$output/$image_name.partial" \
    --out "$output/unpacked"
cmp "$loader/uniLoader" "$output/unpacked/kernel"
mv "$output/$image_name.partial" "$output/$image_name"

(
    cd "$output"
    sha256sum "$image_name" initramfs.cpio.gz > SHA256SUMS
)
