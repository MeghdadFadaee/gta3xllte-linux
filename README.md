# Ubuntu Minimal and Niri on Samsung SM-T515

Native ARM64 Linux on the Galaxy Tab A 10.1 LTE (2019), board `gta3xllte`. The tablet boots from internal eMMC through uniLoader and a board-specific Linux kernel. Ubuntu Base 26.04.1 LTS supplies glibc, APT and systemd. Niri runs a portrait Wayland session with Foot and a touch keyboard.

**Development hardware only.** One unit booted and rebooted into the session with internal Wi-Fi, SSH and APT working. Rendering uses Mesa llvmpipe on simpledrm. No GPU acceleration has been demonstrated. Anyone with physical access to the automatic session can use passwordless sudo. Keep BOOT, RootFS and all installation inputs private. The [Stage 6 installation](docs/stage-6.md) passed two boots on one tablet. Later source changes require separate validation.

- Read the [architecture](PROJECT_OVERVIEW.md), [goals](PROJECT_GOALS.md), [status](PROJECT_STATUS.md), [roadmap and stage reports](docs/roadmap.md) and [development rules](AGENTS.md).
- See the [English study](docs/RESEARCH.md) for experiments, measured results, negative findings and references.
- Use the [handoff checklist](resume.md) for an existing device. Keep the [recovery record](docs/stage-1.md) available offline.

## Development setup

Use a Linux host with rootless Podman, subordinate UID/GID mappings, private mount namespaces and a registered static QEMU AArch64 binfmt interpreter with the F flag. The tested host was x86-64. Provide Bash, GNU coreutils, findutils, tar, gzip, xz, cpio, libarchive (bsdtar), git, patch, make, bc, flex, bison, Perl, Python 3, OpenSSL and development headers, GnuPG including gpgv, e2fsprogs, kmod, pkg-config, Clang, LLD and LLVM tools. Install Rust with Cargo and the standard library for `aarch64-unknown-linux-gnu`. Use a filesystem supporting Unix metadata and a build path without spaces. APT needs network access. No hardware connection is needed to build.

### Local configuration

Start from an empty private workspace or follow [resume on a new host](#resume-on-a-new-host). Never replace an existing device key or configuration during setup.

```bash
umask 077
mkdir -p .build/{inputs,mkbootimg,wifi/stock} .local/{device,patches} .recovery/firmware/images
test -e .env.local || cp .env.example .env.local
chmod 600 .env.local
```

Edit the trusted Bash assignments in `.env.local`. Take the board field from the matching stock BOOT header and PARTUUID from the actual USERDATA partition. Use the existing ext4 UUID, or choose a new UUID only for an explicitly planned format. The example values are placeholders. Keep network credentials and key files under `.local/device/` with mode 0600.

| Input | Purpose |
|---|---|
| `wifi.conf` | Valid wpa_supplicant configuration for this device, including the correct regulatory country and control interface |
| `authorized_keys` | Trusted public key lines for the tablet account over Wi-Fi. Keep the private key in the connecting host's SSH agent or key store |
| `id`, `id.pub` | Separate USB diagnostic identity. For a new installation generate it once with `ssh-keygen -t ed25519 -f .local/device/id`. Load encrypted identities into the agent before batch use |
| `host.pub`, `hosts` | Previous ubuntu-lab host pins. The default SSH helpers read the authenticated pins in `releases/ubuntu-26.04.1-stage6/`. |

### Source inputs

The [private transfer](resume.md) contains the verified inputs for this device. When recreating the cache, use the following locations. Keep original archive bytes. For a fresh Git checkout of the kernel, fetch the tagged tree from `https://kernel.googlesource.com/pub/scm/linux/kernel/git/krzk/linux/` and verify the full object ID before building. Check [input hashes](boot/inputs.sha256), [boot tool hashes](boot/mkbootimg.sha256) and the additional source and firmware digests enforced by the build. Stop on any difference.

| Local path | Origin |
|---|---|
| `.build/kernel/` | Git repository containing [Samsung tree 9fc107eb98607171cc06f6a0cc429c73ed285e33](https://kernel.googlesource.com/pub/scm/linux/kernel/git/krzk/linux/+/9fc107eb98607171cc06f6a0cc429c73ed285e33/), tag `samsung-dt64-7.5`. The build exports that commit. The verified `.recovery/kernel-source.tar.gz` is an alternative export without Git metadata |
| `.build/wifi/linux-fc00f9f2fad40220e00073549b8c1ff10a01cdad.tar.gz` | [T510 reference archive](https://codeload.github.com/Mollomm1/linux-exynos7885/tar.gz/fc00f9f2fad40220e00073549b8c1ff10a01cdad) for FTS, ACPM and SCSC |
| `.local/patches/gta3xllte-wifi-active.patch` | Required private input. [Provenance, hash and licensing](patches/README.md). A public clone alone cannot build the tested wireless driver |
| `.build/mkbootimg/` | [AOSP d2bb0af5ba6d3198a3e99529c97eda1be0b5a093](https://android.googlesource.com/platform/system/tools/mkbootimg/+/d2bb0af5ba6d3198a3e99529c97eda1be0b5a093/), including the gki helper |
| `.recovery/firmware/images/boot.img`, `.build/wifi/stock/vendor.img` | From the [matching Samsung AP](docs/stage-1.md). Decompress the BOOT and VENDOR members using lz4 and convert sparse VENDOR with simg2img to raw ext4. Preserve the CSC PIT separately |

Inside `.build/inputs/` place the following files.

- [Ubuntu Base](https://cdimage.ubuntu.com/ubuntu-base/releases/26.04/release/) ARM64 archive `ubuntu-base-26.04.1-base-arm64.tar.gz` with its corresponding SHA256SUMS and SHA256SUMS.gpg saved as `sums` and `sums.gpg`. Export the Ubuntu CD Image signing key to the binary keyring `cd.gpg`. Verify fingerprint `843938DF228D22F7B3742BC0D94AA3F0EFE21092` independently. Retain the matching signed list when releases rotate.
- [uniLoader b562da46](https://codeload.github.com/ivoszbg/uniLoader/tar.gz/b562da46f625979f91ef2cd30242d90721d0d185) as `uniloader.tar.gz`.
- [Niri 8ed0da44](https://codeload.github.com/niri-wm/niri/tar.gz/8ed0da44d974c32c6877d2f4630c314da0717ecb) as `niri.tgz` and [26.04 vendored dependencies](https://github.com/niri-wm/niri/releases/download/v26.04/niri-26.04-vendored-dependencies.tar.xz) as `vendor.xz`.
- `regulatory.db` and `regulatory.db.p7s` from the signed Arch Linux wireless-regdb 2026.09.03-1 package.

### Build and inspect

The default `T515_ACCESS_PROFILE=lab` starts the development session and USB diagnostics. The optional `console` profile has only been checked on the host. It omits automatic Niri and USB diagnostics, keeps key-only network SSH and requires a password for sudo. Before a console build, create a private SHA-512 crypt hash once with `(umask 077; set -C; openssl passwd -6 >.local/device/console.hash)`. Keep the same profile through packaging and finish. Use a fresh workspace for each profile. Never mix the BOOT and RootFS of different profiles.

Set `T515_TOUCH_OVERVIEW=1` for the optional Niri overview button. Use the same value for the `niri` and `finish` steps. This requires `wayland-scanner` on the build host and uses the Wayland libraries already in the target. In a Niri session, tap the blue button at the top right to toggle the overview. The setting defaults to 0.

Set `T515_MOUSEPAD=1` before `bash boot/build all` or `bash boot/build prepare` to include Mousepad. Launch it by entering `mousepad` in Foot. Use a fresh build workspace when switching the option off, since prepare does not remove packages from an existing root. The option defaults to 0.

The [Stage 6 release](docs/stage-6.md) is the baseline. Full builds and the host restore test default to `ubuntu-stage6`. SSH helpers use its host pins. For the previous installation, select `T515_BOOT_ROOT=ubuntu-lab` during packaging and `T515_ROOT_PROFILE=lab` for SSH. The historical offline INSTALL-EMPTY and ERASE modes still target ubuntu-lab and require its matching BOOT.

The `clean-boot` and `candidate-boot` repacks reuse the tested Stage 6 initramfs for the current and previous root respectively. The maintenance and installer targets use the same release plus `releases/ubuntu-26.04.1/` for the older recovery kernel and reference archive. None requires a temporary Stage 5 candidate. The existing RAM protocol calls the Stage 6 archive `candidate`.

The Stage 7 validation targets `installer-stage7` and `stage7-boot` are tied to the archived candidate described in the [Stage 7 report](docs/stage-7.md). The installer only accepts that archive and places it beside the Stage 6 root. The matching BOOT selects `ubuntu-stage7`. Keep the Stage 6 BOOT available for rollback. Neither build target writes to the tablet.

`bash boot/build adc-draft` compiles the Exynos7885 ADC and clock objects and the board DTB in `.build/adc-draft-kernel/`. Use `bash boot/build adc-probe --resume` to build the full ADC test kernel and package it with the verified Stage 7 initramfs in `.build/adc-probe/`. This test enables raw ADC reads and keeps USB in peripheral mode. The normal release packager rejects the ADC build.

`bash boot/build otg-probe` reuses the tested ADC kernel and enables the two I²C buses for the USB-C controller and interface PMIC. It outputs a BOOT image and a separate one-shot inspection module in `.build/otg-probe/`. The module is loaded from RAM during a hardware test. USB stays in peripheral mode.

`bash boot/build otg-host` builds the experimental dual-role kernel and packages its BOOT image in `.build/otg-host/`. Use `--resume` after source preparation to resume the kernel build. The candidate supports boost for OTG and keeps battery charging disabled.

`bash boot/build otg-control` pairs the recorded Host kernel with the tested Peripheral DTB to isolate the Device Tree changes during boot diagnosis.

Start with an unused `.build/work/`. Keep previous candidates separately. The entry point exports local settings, builds in isolation and never flashes the tablet.

```bash
bash boot/verify-inputs
bash boot/build all
(cd .build/work/release && sha256sum -c SHA256SUMS)
diff -u boot/rootfs/baseline.tsv .build/work/release/packages.tsv
```

The same steps can run individually as `bash boot/build STEP` in order.

1. `kernel` exports the sources, applies board changes and builds Image, DTB and matching modules with LLVM.
2. `prepare` verifies the signed Ubuntu base, runs ARM64 APT in a rootless mount namespace and downloads cross-build inputs separately from runtime packages.
3. `niri` cross-compiles with the locked vendored dependencies and the [software renderer patch](patches/niri-software.patch).
4. `package` checks firmware, prepares modules and a small Ubuntu initramfs, builds uniLoader, packs a 32 MiB Android v1 BOOT and compares the unpacked payload.
5. `finish` configures the system, validates SSH and Niri, and writes the private RootFS, host pins, package list and checksums to `.build/work/release/`.

APT follows signed updates. Review changes against the [measured package inventory](boot/rootfs/baseline.tsv). Keys and build metadata also vary. The archived release is the reference for restoring exact tested artifacts. Treat chroot build inputs as trusted code. Private archives contain keys and Wi-Fi credentials even if their filenames look generic.

## Installation and recovery

This is a board port for an already accessible boot chain. Verify the PIT, hardware identity, geometry, target UUIDs, artifact hashes and recovery access first. Obtain separate, explicit owner approval for each exact image and write scope. The [storage report](docs/stage-2.md) describes the offline installer and its limits. A working Ubuntu root can be recovered with its matching tested BOOT if that root remains intact. A damaged root requires a separate maintenance environment. No unattended flashing or partition-table operations are part of the build.

Only promote a candidate after hardware validation and an ordinary reboot. Preserve the matching BOOT, RootFS, host pins, package inventory, kernel configuration, Image, DTB, measurements and SHA256SUMS under a new private `releases/` directory. Never overwrite the previous verified release.

## Resume on a new host

Follow [resume.md](resume.md) to verify a private handoff, check the deployed identity and measure the device. Read [Stage 6](docs/stage-6.md) before considering any device change.

## Licensing

[MIT](LICENSE) covers original project material except where specifically marked. Kernel, Niri and other upstream changes follow their [respective licenses and notices](patches/README.md). Keep upstream notices intact. The build downloads or consumes third-party software under its own terms. No rights to redistribute firmware, private inputs or compiled bundles are implied.
