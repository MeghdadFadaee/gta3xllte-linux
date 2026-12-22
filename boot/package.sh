#!/usr/bin/env bash
# Package the Ubuntu BOOT and hardware files. No device access.
set -euo pipefail

cd "$(dirname "$0")/.."
project=$PWD
workspace=$project/.build
build=${1:?Usage: bash boot/package.sh KERNEL_BUILD OUTPUT VENDOR_EXT4 STOCK_BOOT}
output=${2:?New output directory required}
vendor=${3:?Raw vendor ext4 image required}
stock_boot=${4:?Official BOOT image required}
root_uuid=${T515_ROOT_UUID:?Set T515_ROOT_UUID for the target installation}
part_uuid=${T515_USERDATA_PARTUUID:?Set T515_USERDATA_PARTUUID for the target tablet}
for id in "$root_uuid" "$part_uuid"; do
    [[ $id =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ ]] || exit 2
done
loader_archive=$workspace/inputs/uniloader.tar.gz
regdb=${REGDB_DIR:-$workspace/inputs}
if [[ -f $build/.adc-draft ]]; then
    echo "The ADC draft is for host validation only." >&2
    exit 2
fi
kernel=$build/kernel-out
modules=$build/modules
root=$output/initramfs
bundle=$output/bundle
files=$bundle/root-files
firmware=$files/lib/firmware
mx140=$firmware/postmarketos/mx140
release=$(cat "$kernel/include/config/kernel.release")
install_modules=$files/lib/modules/$release

[[ $output = /* ]]
test -d "$(dirname "$output")"
test ! -e "$output"
printf '%s\n' \
    "92f5328ae47352f67ca9dcae95dadd536d7bfd1f3417beb8619f3c2ba7003e90  $vendor" \
    "0de3cec5565adf654f24d66376e78370c9e109ac770896132fb1624a76e17440  $stock_boot" \
    "086fe24b79ad8ba3e1f5eed877386bd98ac5655095854181df1e86be510cf732  $loader_archive" \
    "7e236caecd939c8ec98be4870bf30422f28ffef2565a38aaaa2d9ddabd0c2641  $regdb/regulatory.db" \
    "50332f0db09b8bcc719235ec4985c27377f2cc2f42abb7b5dcf951866c5a888a  $regdb/regulatory.db.p7s" |
    sha256sum -c
mkdir -p "$output/loader" "$root" "$install_modules" "$mx140/mx140/debug/common"

for name in mx mx140.bin mx140_wlan.hcf mx140_wlan_t.hcf; do
    debugfs -R "dump /etc/wifi/$name $mx140/$name" "$vendor"
    test -f "$mx140/$name"
done
debugfs -R "dump /etc/wifi/mx140/debug/common/log-strings.bin $mx140/mx140/debug/common/log-strings.bin" "$vendor"
# The official Android v1 BOOT payload begins after its 2048-byte header page.
dd if="$stock_boot" of="$firmware/exynos7885_acpm_fvp.fw" bs=1 skip=15805376 count=12288 status=none
printf '%s\n' \
    "3793478b6df52fe760a89cbcfb258a9c489365ee2d13d9dae8df2f161abadb61  $firmware/exynos7885_acpm_fvp.fw" \
    "2cc929186c161f9ddd2ed52bfec6181e2a9a9cde85dada4b1625b60ed7d95474  $mx140/mx140.bin" \
    "171d92f40236b61625d0eef56c5ad277e1c0b0f184911dd4040cf4194b6b96c6  $mx140/mx140/debug/common/log-strings.bin" |
    sha256sum -c
install -m 644 "$regdb"/regulatory.db{,.p7s} "$firmware/"
install -m 644 "$kernel"/modules.builtin{,.modinfo} "$install_modules/"
for module in drivers/firmware/samsung/acpm-protocol.ko drivers/soc/samsung/exynos-scsc-wifibt.ko \
    drivers/misc/samsung/scsc/scsc_mx.ko drivers/net/wireless/scsc/scsc_wlan.ko \
    drivers/mailbox/exynos7885-acpm-mbox.ko net/rfkill/rfkill.ko net/wireless/cfg80211.ko crypto/sha256.ko; do
    source=$modules/$module
    if [ ! -f "$source" ]; then
        source=$kernel/$module
    fi
    install -D -m 644 "$source" "$install_modules/kernel/$module"
    llvm-strip --strip-debug "$install_modules/kernel/$module"
    printf 'kernel/%s\n' "$module" >> "$install_modules/modules.order"
done
depmod -b "$files" "$release"
modprobe -d "$files" -S "$release" --show-depends scsc_wlan

for name in wifi-active wifi-preflight wifi-stop; do
    install -D -m 755 "boot/$name" "$files/usr/local/sbin/$name"
done
install -d -m 755 "$files/etc/modprobe.d"
printf 'options scsc_mx disable_auto_coredump=1\n' > "$files/etc/modprobe.d/sm-t515-wifi.conf"

# Ubuntu static BusyBox supplies the shell and mount tools. Keep util-linux for filesystem probing.
work=$workspace/work
debs=("$work"/root/tmp/devpkgs/busybox-static_*.deb)
test "${#debs[@]}" = 1
echo "fcf50794faf920455895d7ef103d1c54b9ebf7f18d2e52982dbf3903b7769592  ${debs[0]}" | sha256sum -c -
mkdir -p "$root"/{bin,sbin,lib/aarch64-linux-gnu,dev,proc,sys,mnt,etc,t515}
bsdtar -xOf "${debs[0]}" 'data.tar.*' | bsdtar -xOf - ./usr/bin/busybox >"$root/bin/busybox"
chmod 755 "$root/bin/busybox"
applets=$(qemu-aarch64-static "$root/bin/busybox" --list)
for tool in sh cat cp grep ln mkdir mount sleep switch_root umount; do
    grep -Fxq "$tool" <<<"$applets"
    ln -s busybox "$root/bin/$tool"
done
install -m755 "$work/root/usr/sbin/blkid" "$root/sbin/"
install -m755 "$work/root/usr/lib/ld-linux-aarch64.so.1" "$root/lib/"
install -m755 "$work/root/usr/lib/aarch64-linux-gnu/"{libc.so.6,libblkid.so.1} "$root/lib/aarch64-linux-gnu/"
qemu-aarch64-static -L "$root" "$root/sbin/blkid" --version
install -m755 boot/init-emmc "$root/init"
case ${T515_BOOT_ROOT:-ubuntu-stage6} in
    ubuntu-stage6) ;;
    ubuntu-lab) sed -i 's|/mnt/ubuntu-stage6|/mnt/ubuntu-lab|g' "$root/init" ;;
    *) echo "Invalid T515_BOOT_ROOT" >&2; exit 2 ;;
esac
grep -Fq "mount -o bind /mnt/${T515_BOOT_ROOT:-ubuntu-stage6} /ubuntu" "$root/init"
printf 'BOOT root: %s\n' "${T515_BOOT_ROOT:-ubuntu-stage6}"
qemu-aarch64-static "$root/bin/busybox" sh -n "$root/init"
printf '%s\n' "$root_uuid" >"$root/etc/tablet-root-uuid"
printf '%s\n' "$part_uuid" >"$root/etc/tablet-root-partuuid"
case ${T515_ACCESS_PROFILE:-lab} in
    lab) install -m644 boot/usb/{usb,usb.service} boot/systemd/allow-software.conf .local/device/id.pub "$root/t515/" ;;
    console) ;;
    *) exit 2 ;;
esac
(cd "$root" && find . -print0 | LC_ALL=C sort -z |
    cpio --null -o -H newc --owner=0:0 --reproducible --quiet) |
    gzip -n -6 > "$output/initramfs.cpio.gz"
tar --strip-components=1 -xf "$loader_archive" -C "$output/loader"
KERNEL_OUT="$kernel" UNILOADER_DIR="$output/loader" \
    bash boot/package-image.sh "$output" boot-sm-t515-ubuntu.img
