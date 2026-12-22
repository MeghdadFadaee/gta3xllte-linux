#!/usr/bin/env bash
# Build the SM-T515 kernel and its matching SCSC modules without modifying the inputs.
set -euo pipefail

cd "$(dirname "$0")/.."
project=$PWD
workspace=$project/.build
output=${1:?Usage: bash boot/build-kernel.sh ABSOLUTE_NEW_OUTPUT_DIR}
kernel_commit=9fc107eb98607171cc06f6a0cc429c73ed285e33
reference_commit=fc00f9f2fad40220e00073549b8c1ff10a01cdad
reference_archive=${WIFI_REFERENCE_ARCHIVE:-$workspace/wifi/linux-$reference_commit.tar.gz}
kernel_repo=${KERNEL_SOURCE_REPO:-$workspace/kernel}
scsc_patch=${T515_SCSC_PATCH:-$project/.local/patches/gta3xllte-wifi-active.patch}

[[ $output = /* ]]
test -d "$(dirname "$output")"
src=$output/linux
ref=$output/reference
out=$output/kernel-out
mod=$output/modules

adc_draft=${T515_ADC_DRAFT:-0}
otg_host=${T515_OTG_HOST:-0}
case $adc_draft in
    0|1) ;;
    *) echo "Invalid T515_ADC_DRAFT. Use 0 or 1." >&2; exit 2 ;;
esac
case $otg_host in
    0) ;;
    1) test "$adc_draft" = 1 ;;
    *) echo "Invalid T515_OTG_HOST. Use 0 or 1." >&2; exit 2 ;;
esac

if [[ ${2:-} = --resume ]]; then
    test -f "$output/.wifi-sources-ready"
    if [[ -f $output/.adc-draft ]]; then
        test "$adc_draft" = 1
    else
        test "$adc_draft" = 0
    fi
    if [[ -f $output/.otg-host ]]; then
        test "$otg_host" = 1
    else
        test "$otg_host" = 0
    fi
else
    test "$#" -eq 1
    test ! -e "$output"
    if [[ ! -r $scsc_patch ]]; then
        printf 'The private SCSC patch is required. See patches/README.md.\n' >&2
        exit 1
    fi
    if ! printf '%s  %s\n' d5dab25926689a5e8c688607a143f44c7c5d779f5e6ec860679789e793afe36c "$scsc_patch" | sha256sum -c --status; then
        printf 'The private SCSC patch SHA-256 does not match the tested revision.\n' >&2
        exit 1
    fi
    printf '%s  %s\n' 47876e84cdd32223465ef86511554f011ad0f003cc8022ea554f8afcf595db08 "$reference_archive" | sha256sum -c
    mkdir "$output"
    mkdir "$src" "$ref" "$out" "$mod"
    if git -C "$kernel_repo" cat-file -e "$kernel_commit^{commit}" 2>/dev/null; then
        git -C "$kernel_repo" archive "$kernel_commit" | tar -xf - -C "$src"
    else
        archive=$project/.recovery/kernel-source.tar.gz
        printf '%s  %s\n' 656764a89fbc747043901d60034fc5a2125edce86a8424804dd74a967df162f7 "$archive" | sha256sum -c
        tar -xzf "$archive" -C "$src"
    fi
    tar -xf "$reference_archive" --strip-components=1 -C "$ref"
    for p in gta3xllte-usb-restart gta3xllte-touchscreen gta3xllte-fts-driver-build; do
        patch --fuzz=0 -s -d "$src" -p1 < "$project/patches/$p.patch"
    done
    if [[ $adc_draft == 1 ]]; then
        patch --fuzz=0 -s -d "$src" -p1 < "$project/patches/gta3xllte-adc-draft.patch"
        cp "$project/boot/adc-draft.dtsi" "$src/arch/arm64/boot/dts/exynos/"
        printf '\n#include "adc-draft.dtsi"\n' >> "$src/arch/arm64/boot/dts/exynos/exynos7885-gta3xllte.dts"
        touch "$output/.adc-draft"
    fi
    if [[ $otg_host == 1 ]]; then
        for driver in drivers/mfd/s2mu005.c drivers/mux/s2mu005.c \
            drivers/power/supply/s2mu005_charger.c drivers/usb/typec/s2mm005.{c,h}; do
            install -m 644 "$ref/$driver" "$src/$driver"
        done
        for binding in usb/samsung,s2mm005.yaml mfd/samsung,s2mu005.yaml \
            mux/samsung,s2mu005-mux.yaml power/supply/samsung,s2mu005-charger.yaml; do
            install -D -m 644 "$ref/Documentation/devicetree/bindings/$binding" \
                "$src/Documentation/devicetree/bindings/$binding"
        done
        patch --fuzz=0 -s -d "$src" -p1 < "$project/patches/gta3xllte-otg-vbus-guard.patch"
        patch --fuzz=0 -s -d "$src" -p1 < "$project/patches/gta3xllte-otg-host.patch"
        cp "$project/boot/usb/otg-host.dtsi" "$src/arch/arm64/boot/dts/exynos/"
        printf '\n#include "otg-host.dtsi"\n' >> "$src/arch/arm64/boot/dts/exynos/exynos7885-gta3xllte.dts"
        touch "$output/.otg-host"
    fi
    cp "$ref/drivers/input/touchscreen/fts1ba90a.c" "$src/drivers/input/touchscreen/"
    cp "$project/boot/wifi-active.dtsi" "$src/arch/arm64/boot/dts/exynos/"
    printf '\n#include "wifi-active.dtsi"\n' >> "$src/arch/arm64/boot/dts/exynos/exynos7885-gta3xllte.dts"

    # In-tree support supplies the ACPM configuration and kernel ABI.
    cp "$ref"/drivers/firmware/samsung/{Makefile,exynos-acpm.c,exynos-acpm.h,exynos-acpm-pmic.c,exynos-acpm-pmic.h} "$src/drivers/firmware/samsung/"
    cp "$ref/include/linux/firmware/samsung/exynos-acpm-protocol.h" "$src/include/linux/firmware/samsung/"
    cp "$ref/drivers/mailbox/exynos7885-acpm-mbox.c" "$src/drivers/mailbox/"
    cp "$ref"/drivers/soc/samsung/{exynos-scsc-*,scsc_mif_abs.h} "$src/drivers/soc/samsung/"
    patch --fuzz=0 -s -d "$src" -p1 < "$project/patches/gta3xllte-wifi-kbuild.patch"

    # Keep the client and platform fixes in the matching external module build.
    mkdir -p "$mod"/{drivers/{misc/samsung,net/wireless,firmware,soc/samsung},include}
    cp -a "$ref/drivers/misc/samsung/scsc" "$mod/drivers/misc/samsung/"
    cp -a "$ref/drivers/net/wireless/scsc" "$mod/drivers/net/wireless/"
    cp -a "$ref/drivers/firmware/samsung" "$mod/drivers/firmware/"
    cp -a "$ref/include/scsc" "$mod/include/"
    cp "$ref"/drivers/soc/samsung/{exynos-scsc-*,scsc_mif_abs.h} "$mod/drivers/soc/samsung/"
    patch --fuzz=0 -s -d "$mod" -p1 < "$scsc_patch"
    cat > "$mod/Kbuild" <<'EOF'
obj-m += drivers/misc/samsung/scsc/ drivers/net/wireless/scsc/
obj-m += drivers/firmware/samsung/ drivers/soc/samsung/
EOF
    cat > "$mod/drivers/soc/samsung/Makefile" <<'EOF'
obj-m := exynos-scsc-wifibt.o
exynos-scsc-wifibt-y := exynos-scsc-wifibt-main.o exynos-scsc-mif-intr.o exynos-scsc-shared-rail.o
EOF
    touch "$output/.wifi-sources-ready"
fi

export ARCH=arm64 LLVM=1
export KBUILD_BUILD_USER=${KBUILD_BUILD_USER:-builder}
export KBUILD_BUILD_HOST=${KBUILD_BUILD_HOST:-sm-t515}
export PATH="$workspace/host/usr/bin:$PATH"
config="$project/boot"
# Reapply seed options after their dependencies become selectable (UNIX, TMPFS, GPIO and CMDLINE).
fragments=("$config/minimal.config" "$config/kernel.config")
if [[ $adc_draft == 1 ]]; then fragments+=("$config/adc-draft.config"); fi
if [[ $otg_host == 1 ]]; then fragments+=("$config/usb/otg-host.config"); fi
KCONFIG_ALLCONFIG="$config/minimal.config" make -C "$src" O="$out" allnoconfig
"$src/scripts/kconfig/merge_config.sh" -m -O "$out" "$out/.config" "${fragments[@]}"
make -C "$src" O="$out" olddefconfig
for fragment in "${fragments[@]}"; do
    if grep -Fxvf "$out/.config" "$fragment"; then echo "Unmet kernel options" >&2; exit 1; fi
done
if [[ $adc_draft == 1 && $otg_host == 0 && ${T515_ADC_PROBE:-0} != 1 ]]; then
    make -C "$src" O="$out" -j "${JOBS:-4}" exynos/exynos7885-gta3xllte.dtb \
        drivers/iio/adc/exynos_adc.o drivers/clk/samsung/clk-exynos7885.o
    exit 0
fi

make -C "$src" O="$out" -j "${JOBS:-4}" Image exynos/exynos7885-gta3xllte.dtb modules
make -C "$out" M="$mod" -j "${JOBS:-4}" \
    CONFIG_SCSC_CORE=m CONFIG_SCSC_CORE_CM=m CONFIG_SCSC_WLAN=m CONFIG_EXYNOS_ACPM_PROTOCOL=m \
    CONFIG_SCSC_WLAN_MAX_INTERFACES=3 CONFIG_SCSC_WLAN_GSCAN_ENABLE=y CONFIG_SCSC_WLAN_WES_NCHO=y \
    KCFLAGS="-I$mod/include -I$mod/include/scsc -I$mod/drivers/misc/samsung/scsc \
      -DCONFIG_SCSC_WLAN_MAC_ADDRESS_FILENAME='\"/etc/wifi/mac-address\"' \
      -DCONFIG_SCSC_CORE_TOOL_LOCATION='\"/usr/bin\"' \
      -DCONFIG_SCSC_CORE_FW_LOCATION='\"/lib/firmware/postmarketos/mx140\"'" modules
