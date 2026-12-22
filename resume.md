# Resume on a new Linux host

Read [status](PROJECT_STATUS.md), [goals](PROJECT_GOALS.md), [architecture](PROJECT_OVERVIEW.md), [roadmap](docs/roadmap.md) and the [Stage 7 report](docs/stage-7.md). Review Git status, staged and unstaged diffs, untracked files and the owner-approved revision. A fresh public checkout contains build code, licenses and documentation. Recovery assets travel separately.

## Verify the handoff

The owner transfer directory for the tested device contains `private.tar`, `kernel-source.tar.gz`, `device.tar` and `SHA256SUMS`. These files are sensitive and are **not encrypted by tar**. Use encrypted storage and transport. Confirm the manifest digest through a trusted channel. Keep a copy away from the tablet and the development workspace.

- `private.tar` contains the installation environment, USB identity, authorized keys, host pins, wireless credentials, restricted SCSC patch, release, boot tools, source archives, stock BOOT, CSC PIT and raw vendor image.
- `kernel-source.tar.gz` is the kernel source export. SHA‑256 is `656764a89fbc747043901d60034fc5a2125edce86a8424804dd74a967df162f7`.
- `device.tar` preserves the hardware PIT, decoded table and a later package inventory. Its inventory path belongs to an earlier workspace. Extract only the PIT files into the new checkout.
- Transfer the full matching Samsung firmware ZIP separately for stock recovery. Its SHA‑256 and the recovery tools are in [Stage 1](docs/stage-1.md). The smaller private transfer covers the Ubuntu build and limited BOOT recovery.

On a **fresh** checkout set `TRANSFER_DIR` to the absolute path of the verified private directory. Inspect archive members first. Avoid extracting over existing credentials, releases or workspaces.

```bash
umask 077
(cd "$TRANSFER_DIR" && sha256sum -c SHA256SUMS)
tar -tf "$TRANSFER_DIR/private.tar"
tar -tf "$TRANSFER_DIR/device.tar"
tar --keep-old-files -xf "$TRANSFER_DIR/private.tar"
tar --keep-old-files -xf "$TRANSFER_DIR/device.tar" \
    .recovery/firmware/device-SM-T515.pit .recovery/firmware/device-SM-T515.pit.txt
install -m600 "$TRANSFER_DIR/kernel-source.tar.gz" .recovery/kernel-source.tar.gz
chmod 700 .local .build .recovery releases
chmod 600 .env.local .local/device/* .local/patches/*
(cd releases/ubuntu-26.04.1 && sha256sum -c SHA256SUMS)
bash boot/verify-inputs
(cd .build/mkbootimg && sha256sum -c ../../boot/mkbootimg.sha256)
sha256sum .local/patches/gta3xllte-wifi-active.patch .recovery/kernel-source.tar.gz
```

Compare the SCSC digest with the [patch record](patches/README.md). Check the device-specific settings against the trusted record. The original host's network SSH agent, relay credentials, local tool installations and system permissions are separate. Recreate any required relay alias and pin it independently on the new host. Do not copy the hardware identifiers, credentials or firmware to another device.

The original transfer predates Stage 6. Transfer the private `releases/ubuntu-26.04.1-stage6/` and `releases/stage-6-boot/` directories and the separate live backup of the previous root securely. Verify their manifests against trusted copies. Keep the original USB identity and both sets of host pins. The installer refuses an existing destination. No temporary build outputs are needed for the pinned repacks. The original Samsung ZIP replaces its five extracted TAR files for storage. Verify it against Stage 1 before extracting them again.

## Host checks

Use the [build requirements](README.md#development-setup). Confirm rootless mappings, static AArch64 binfmt, Rust target, QEMU, kmod and firmware extraction tools. Verify the archive without touching a block device. Choose a new destination each time.

```bash
podman unshare cat /proc/self/uid_map
rustc --print target-libdir --target aarch64-unknown-linux-gnu
qemu-aarch64-static --version
podman unshare bash boot/rootfs/test-restore releases/ubuntu-26.04.1-stage7-touch ubuntu-stage7
```

## Read-only device verification

On the tablet, run `netfix` to view Wi-Fi association, IPv4 and service status. Run `netfix fix` to reconnect the saved network and renew DHCP from the local terminal. For an installation that uses a DHCP reservation, transfer the optional private `.local/device/wlan.link` into the new build workspace. The RootFS build installs it as a systemd link configuration.

The Stage 7 root uses `export T515_ROOT_PROFILE=stage7` and the pins in `releases/ubuntu-26.04.1-stage7-touch/`. Transfer this private directory with its manifest. After an authorized rollback to Stage 6, unset the variable to use its default pins. After an authorized rollback to ubuntu-lab, use `export T515_ROOT_PROFILE=lab`. This only selects host pins. Use the existing agent or key store on the host that connects to the tablet. Set `T515_SSH_RELAY` only when needed. A private DHCP cache in `.local/device/ip.local` takes precedence over `T515_SSH_HOST`. The transfer captures the address at backup time. A stale address can look like a boot failure. With a trusted USB cable and temporary read/write permission on the correct ACM node, run `bash boot/usb/update-ip` to refresh it using the pinned SSH identity. Re-enumeration can expire temporary permissions.

The last verified running BOOT is the experimental Host image in `.build/otg-host/`. It uses the same Stage 7 root and SSH pins. Use network SSH for this image. The verified rollback image is in `releases/ubuntu-26.04.1-stage7-touch/`. Charging is disabled in the Host image. Check the roadmap for the remaining USB tests.

```bash
bash boot/tablet-ssh 'uname -r; findmnt -no SOURCE /; cat /proc/1/comm'
bash boot/tablet-ssh 'sudo -n sha256sum /dev/mmcblk0p15; sha256sum /usr/local/bin/niri /etc/niri/config.kdl'
bash boot/tablet-ssh 'systemctl is-active sm-t515-wifi ssh niri-lab t515-usb; systemctl --failed --no-legend'
bash boot/tablet-ssh 'dpkg-query -W' | diff -u releases/ubuntu-26.04.1-stage7-touch/packages.tsv -
bash boot/tablet-ssh < boot/measure
```

Compare with [Stage 7](docs/stage-7.md), the [Stage 6 rollback reference](docs/stage-6.md) and [recorded digests](docs/RESEARCH.md#111-source-and-artifact-identifiers). The optional `bash boot/tablet-ssh < boot/benchmark` opens temporary Foot windows and measures IPC visibility. Keep output private. Report missing inputs or differences before planning any writes. Wait for the owner's decision before beginning the next stage.
