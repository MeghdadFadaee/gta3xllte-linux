# Patch provenance and licensing

These patches modify the pinned upstream sources identified in the [build](../README.md#development-setup) and [recovery](../docs/stage-1.md) instructions. Keep the upstream copyright and license notices when applying or redistributing modifications. The repository's MIT grant applies to the separately identified original project material.

| File | Licensing scope |
|---|---|
| `gta3xllte-touchscreen.patch` | The Samsung-tree board DTS carries the legacy `GPL-2.0` SPDX label, equivalent to `GPL-2.0-only`. The changes follow [GPL-2.0-only](../LICENSES/GPL-2.0-only.txt). |
| `gta3xllte-fts-driver-build.patch` and `gta3xllte-wifi-kbuild.patch` | Linux Kbuild and Kconfig changes follow the patched files' `GPL-2.0` or `GPL-2.0-only` notices. |
| `gta3xllte-usb-restart.patch` | The DTS, PHY driver and PMU header carry `GPL-2.0` or `GPL-2.0-only`. The three bindings offer `GPL-2.0-only OR BSD-2-Clause`. This patch uses the GPL option for the binding changes. The upstream files retain their dual-license notices. |
| `gta3xllte-wifi-active.patch` (local input) | The ACPM and Exynos platform hunks follow `GPL-2.0-only`. Redistribution of the Samsung SCSC hunks remains unresolved. See the [provenance review](../docs/stage-3.md). |
| `niri-software.patch` | Local change to [Niri 26.04, tty.rs](https://github.com/niri-wm/niri/blob/8ed0da44d974c32c6877d2f4630c314da0717ecb/src/backend/tty.rs). The patch follows the upstream [GPL-3.0-or-later](../LICENSES/GPL-3.0.txt) license. The opt-in exception permits software EGL on the primary node only. Keep the corresponding source and modifications with any binary distribution. |
| [`boot/wifi-active.dtsi`](../boot/wifi-active.dtsi) | The existing `GPL-2.0-only` SPDX notice governs this Device Tree fragment. |
| `samloader-fus-https.patch` | Local HTTPS changes to the pinned samloader source follow [Apache-2.0](../LICENSES/Apache-2.0.txt). Keep the upstream attribution and identify the files changed if distributing a modified source tree. |

See the [Linux kernel licensing rules](https://docs.kernel.org/process/license-rules.html) for the scope of source-file SPDX notices and dual licensing.

## Local Wi‑Fi build input

After cloning, transfer your own verified copy of `gta3xllte-wifi-active.patch` privately to `.local/patches/` with mode `0600`. To use another location, export `T515_SCSC_PATCH` or set it in `.env.local` for automatic export by the [build instructions](../README.md#development-setup). The tested patch has SHA‑256 `d5dab25926689a5e8c688607a143f44c7c5d779f5e6ec860679789e793afe36c`. A fresh build checks the hash before preparing the sources. The public source snapshot excludes this file, generated modules and related release artifacts.
