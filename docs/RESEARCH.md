# Native ARM64 Linux on the Samsung Galaxy Tab A 10.1 LTE (SM-T515)

**A single-device study of storage, wireless bring-up and a software-rendered Wayland session**
Engineering record, 12–13 December 2026. Target board `gta3xllte`. Measurements are preliminary.

## Abstract

We investigated whether an LTE tablet with roughly 2 GiB of RAM could boot a general-purpose GNU/Linux system from internal storage, connect to a network and present a touch-operated desktop. A small RAM-based Linux environment isolated the boot path. Alpine Linux and Xfce then provided an eMMC reference system. A second implementation paired Ubuntu Base 26.04.1 ARM64 with systemd and Niri 26.04. It reached a 1200 × 1920 Wayland session, installed an official package online and recovered the session and package after an ordinary reboot. The compositor required a local change to accept Mesa software rendering. Measured memory in use, defined as total minus available, was 248.5 MiB for one Xfce observation and 230.1–237.3 MiB for two Niri observations. These samples establish feasibility on this device. They cannot establish a distribution-level performance advantage, sustained frame rate or battery life.

## 1. Motivation and research objectives

The device was available for repeated physical recovery and had a built-in touchscreen, eMMC and a constrained memory budget. Its Exynos platform also had related community work from which to test specific hypotheses. The engineering questions were whether the existing boot chain could start AArch64 Linux, which board functions could survive replacement of Android userspace, and whether a familiar server environment could coexist with a usable touch session. Cellular telephony and a complete multimedia stack were outside the migration experiment.

## 2. Hardware and technical background

The target was one Exynos 7904 tablet with eight CPUs, a 32 GB-class eMMC and Mali-G71 MP2 graphics. Android 11 exposed a 32-bit userspace and a 4.4.177-series kernel. ARM64 kernel and userspace execution were subsequently observed on the hardware. Android reported an unlocked boot state. This observation applies to the test device. No inference about other units' hardware fuses follows.

The stock firmware reference was T515XXU8CVL1. The existing bootloader accepted an Android boot image v1 container with 2048-byte pages. A board-specific uniLoader embedded the kernel Image, DTB and compressed initramfs. The bootloader, separate DTB and DTBO partitions, recovery, radio and calibration data remained outside the Linux write set. The LTE board used an Exynos7885-family device tree. That source name alone does not establish interchangeability between boards.

| Partition | Starting sector | Sectors of 512 bytes | Use |
|---|---:|---:|---|
| BOOT, p15 | 227328 | 65536 | Single 32 MiB padded boot image |
| USERDATA, p33 | 8488960 | 52568064 | Internal ext4 filesystem |

There were no paired BOOT slots in the observed map. Reserving the last 20 KiB of USERDATA left 6,571,003 blocks of 4096 bytes for ext4. See the [partition inventory](stage-0.md) and [recovery checks](stage-1.md).

## 3. Related work

The [Samsung kernel maintainer tree][kernel] supplied the board base. The [USB SoC series][usb] and [board changes][board] informed the peripheral and restart work. The [T510 port recipe][recipe] and its [Exynos7885 kernel source][reference] supplied concrete implementations of the touchscreen and wireless components. We compared them with [related Android kernel sources][android] and firmware extracted from this model. The T510 is a useful reference for shared silicon, but its Wi-Fi-only configuration cannot establish safe coexistence with a cellular subsystem.

[uniLoader][loader] and [AOSP boot tools][aosp] provided the packaging path. The display work builds on [Linux DRM/KMS][kms], [Mesa][mesa] and [Niri][niri] with Smithay. This report describes an integration and a specific set of tests. It makes no priority claim.

## 4. Methodology and risk control

We distinguished host builds and user-mode emulation, on-device RAM tests, chroot execution under an existing kernel, and independent boots from eMMC. Each answers a different question. A successful cross-build says little about a driver's power sequencing. Running a binary in a chroot cannot establish PID 1 behavior.

Before writing BOOT, the project captured the partition map and the matching stock boot image. The official recovery ZIP passed archive integrity checks and five TAR MD5 checks. The first 5,572 bytes of the 8,192-byte device PIT agreed with the CSC PIT. All 38 parsed entries matched. The device dump had additional nonzero data. The AVB digest agreed with the original device report. Verification of SYSTEM, VENDOR and PRODUCT exposed discrepancies in the first block, so a complete independent firmware trust-chain verification is outside the evidence.

The workflow required a separate owner decision for each destructive operation, a named partition, image digest, size check and a preserved fallback. A separate PIT read followed by a resumed session sometimes failed before upload. For the successful Ubuntu flashes, Heimdall compared the supplied PIT to the device table in the same session and wrote BOOT only. The boot image was later hashed from Linux. Root selection checked partition geometry, PARTUUID, filesystem UUID and type before handing control to the installed system.

## 5. Initial native Linux implementation

### 5.1 From a boot marker to touch input

The first image deliberately omitted eMMC and networking. An Alpine 3.23.5 ARM64 initramfs printed a marker from /init after reboot. The owner observed the marker on the panel. This isolated boot and console output before storage writes. Early USB enumeration was intermittent, including error −71. A different host port yielded CDC ACM command access. ECM enumeration alone did not establish reliable IP transport.

Board data from the stock DTBO informed the touchscreen wiring and two regulator definitions. The imported FTS1BA90A driver produced multitouch coordinates and BTN_TOUCH events. Xorg modesetting on simpledrm reported 1200 × 1920. The owner confirmed Xfce 4.20, touch response and typing with Matchbox Keyboard in RAM.

### 5.2 Internal storage and reboot

After a read-only probe, the original project formatted USERDATA with explicit approval and installed a signed-package Alpine system on ext4. A persistent test file was recovered during diagnostics. The first restart investigation found that the board described a syscon reset path while the corresponding driver was disabled. Enabling CONFIG_POWER_RESET_SYSCON and retesting yielded an ordinary reboot and a returning Xfce session. A saved shutdown timestamp mitigated the absence of an RTC driver. It could not account for time spent powered off.

### 5.3 Wi-Fi bring-up

The wireless path involved Samsung SCSC, ACPM firmware, mailbox communication, shared power and external modules. An inert probe validated the firmware and IRQ handling with USERDATA read-only. The first probe had not yet staged or executed the radio firmware. The 12,288-byte FVP image matched the reference at offset 15,803,328 in the stock kernel payload, or 15,805,376 from the beginning of BOOT. The matching [downstream FVP][fvp] and [related firmware set][fw] provided independent comparison points.

An early active attempt failed with EILSEQ. Masking the watchdog interrupt after its first notification allowed a valid diagnostic record to be collected. Forced packing had changed the two shared structures mxstreamconf and mxconf from 24 and 176 bytes to 22 and 162. Restoring the reference layout and retaining size checks preceded a successful WLAN start confirmation. These changes were tested together. Their individual effects were not isolated.

A panic could leave the radio powered. A bounded stop operation once timed out at sequencer state 0x2d. The subsequent clean shutdown path observed a stop confirmation, returned the driver to inert and cleared residual power state. RAM tests recorded 26 and 43 visible BSS entries on either side of one restart. Association, DHCP, DNS and verified HTTPS were tested separately. The early clock initially read 1970, which mattered for certificate validation. Successful eMMC tests later established automatic Wi-Fi and remote administration.

### 5.4 Remote access and the baseline

The reference installation ran Alpine 3.23.8, musl, OpenRC, Xfce and key-only Dropbear. OpenSSH had failed while clearing its login grace timer. The kernel omitted POSIX timers and seccomp. This experience motivated checking the actual merged kernel configuration before considering a different userspace. A working SSH alternative on the reference system did not resolve the general timer limitation.

## 6. Architectural evaluation

The owner prioritized a familiar server administration model, wider compatibility with glibc binaries and a configurable Wayland workspace. Ubuntu Base offered a small official ARM64 entry point with APT. The experiment deliberately avoided the full desktop metapackage. Niri was chosen to test a scrolling workspace on the portrait panel. More dependencies and the cost of maintaining a compositor patch were acceptable only if the resulting system left useful memory for applications.

The existing ext4 volume provided enough room to stage a second directory during testing. The new initramfs bind-mounted the selected directory, detached its parent mount and switched root. The previous installation could be reached by restoring its own BOOT during evaluation. No boot selector or partition-table change was needed. Ubuntu is now the sole supported target. The on-disk directory name remains part of the tested BOOT contract.

## 7. Ubuntu and Niri implementation

### 7.1 Userspace and kernel

The host verified the [Ubuntu Base image][base] using the signed SHA256SUMS list. QEMU user-mode, binfmt and a rootless Podman user namespace ran ARM64 APT and package scripts. The build used signed Ubuntu archives and suppressed recommended packages. Relevant kernel changes included POSIX timers, seccomp filtering, namespaces, cgroup controllers, BPF system calls, autofs, file handles, tmpfs ACLs and SYSCTL. A previous fragment named PROC_SYSCTL did not enable the required interface on this tree. The final system reported cgroup2fs.

A systemd unit prepared the radio and ran wpa_supplicant. Networkd handled DHCP independently. Resolved and timesyncd provided DNS and time synchronization. Key-only OpenSSH enabled administration. The first Ubuntu BOOT reached tty1, as confirmed by a photograph. An SSH failure at a stale address initially obscured the successful boot. The second image requested a graphical session and exposed an authenticated serial diagnostic path. This allowed inspection of the assigned IP without entering commands at the local console. Wi-Fi SSH subsequently worked. The address changed again after reboot. The driver's random-address fallback is one plausible explanation. The experiment did not trace the full address-selection path.

### 7.2 Graphics and input

Only card0 and a simple-framebuffer driver were observed. No render node was present. A DRM resource query showed a connected Unknown-1 at a nominal 60 Hz. Automatic GBM probing in eglinfo failed, while surfaceless EGL reported llvmpipe. A [direct probe](../boot/niri/probe-gbm.c) opened card0, created a GBM device, initialized EGL 1.5 and exported DMA-BUF descriptors from XRGB8888 buffers with a 4864-byte stride. This established allocation and export. The later compositor session supplied separate display evidence.

[Niri's TTY backend][guard] excludes software EGL devices because of cross-renderer DMA-BUF import problems and leasing concerns. A [local patch](../patches/niri-software.patch) permits software EGL only on the primary render node when T515_TRY_SOFTWARE=1. The build used no default Cargo features. An ordinary systemd service with a PAM session and logind started the compositor. Native Niri systemd integration, screencasting and Xwayland were outside this test.

The live renderer reported OpenGL ES 3.2, Mesa 26.2.4 and llvmpipe with LLVM 22.1.2. A scale of 2 gave a logical 600 × 960 workspace. Foot was a native Wayland client. The compositor listed English and Persian XKB layouts. wvkbd-mobintl was explicitly configured for full, persian and special layers. Wayland advertised touch, virtual keyboard and layer shell. The owner responded positively to typing prompts. No exact keystroke transcript, independent Persian shaping check or controlled typing accuracy test was collected.

## 8. Experimental results

### 8.1 Measurements and uncertainty

All rows below refer to the same physical device on eMMC. The reference observation preceded migration. The two graphical Ubuntu observations bracket a package installation, a keyboard configuration change and an ordinary reboot. The intermediate observation was made five seconds after stopping niri-lab, with system services and remote access still present. This is a stopped-session measurement, not a dedicated headless boot.

| Observation | Total KiB | Available KiB | In use MiB | Non-idle ticks / total over 10 s | Numeric proc entries | Services |
|---|---:|---:|---:|---:|---:|---:|
| Alpine 3.23.8 and Xfce | 1,985,372 | 1,730,916 | 248.5 | 0 / 8,006 | 152 | 13 |
| Ubuntu and Niri, first graphical boot | 1,982,556 | 1,739,572 | 237.3 | 23 / 8,016 | 163 | 13 |
| Ubuntu, session stopped | 1,982,556 | 1,873,268 | 106.7 | 3 / 8,015 | 157 | 11 |
| Ubuntu and Niri, after reboot | 1,982,556 | 1,746,952 | 230.1 | 4 / 8,019 | 164 | 13 |

In use = (MemTotal − MemAvailable) / 1024 from /proc/meminfo. This is a system-wide estimate that accounts for reclaimable memory. CPU samples used the aggregate cpu line of /proc/stat and the change in all ticks except idle divided by total tick change. Guest fields were zero and iowait did not change within each interval. Rounded percentages were 0.00%, 0.29%, 0.04% and 0.05%. At this resolution, zero means no non-idle ticks observed during that interval. Numeric /proc entries include kernel threads and sampling processes. The OpenRC count used started entries. The systemd count used running service units. Their semantics differ.

The sum of du -sk for the reference system's main directories was 721,880 KiB. Ubuntu initially occupied 502,888 KiB in the staged tree. After APT use and reboot, du -skx / measured 731,540 KiB, including 111,404 KiB of package indexes and 106,440 KiB under /var/cache. The staging archive and the parent filesystem were outside the Ubuntu root. The methods, cache history and package sets differ. Filesystem-wide df would include both directory trees. There is no controlled estimate of intrinsic installation overhead.

### 8.2 Boot, interaction and persistence

| Test | Result | Scope |
|---|---|---|
| First graphical boot | 0.602 s kernel + 7.183 s userspace = 7.785 s | multi-user.target at 4.751 s of userspace |
| Ordinary reboot | 0.660 s kernel + 6.515 s userspace = 7.175 s | multi-user.target at 4.137 s of userspace |
| Launch Foot three times | 502, 361, 433 ms | Request to first IPC observation of a matching application ID |
| Network and package management | DNS, time synchronization, APT update, tree 2.3.1-1 installation | ARM64 package obtained over internal Wi-Fi |
| Persistence | Changed boot ID, identical BOOT and configuration hashes, tree still executable | One deliberate normal reboot of the graphical version |
| Service health | No failed units, zero automatic Niri restarts in the final check | Short observation window |

The [boot timer][time] excludes the physical power-button to first-interaction interval. The [launch sampler](../boot/benchmark) included command execution, polling and IPC overhead, with 20 ms sleeps between unsuccessful polls. It did not time first presentation on the panel. There is no matching Xfce launch or boot-time series. One application was visible on returning from the tests. No frame-time trace was recorded.

The compositor reported missing EDID information, unsupported signaled sync objects and vblank throttling. One libinput message reported 137 ms of event processing lag on the touch controller. No such warning appeared in the short post-reboot check. The advertised 60 Hz mode cannot be read as 60 rendered frames per second.

## 9. Discussion and decision

The boot and persistence checks support using Ubuntu as the main system on this unit. Direct GBM initialization explains why a failed automatic display probe was insufficient to reject the software path. The reduced compositor feature set and the different background services could contribute to the observed memory difference. Sampling time, kernel options and cache state also changed. The experiment cannot assign a causal effect to glibc, Wayland or the distribution.

The owner selected Ubuntu Minimal and Niri after the trial. The decisive practical advantages were familiar server tools, official ARM64 package installation and a touch session that recovered without physical keyboard input. The principal maintenance costs are external driver integration and a custom Niri build. The choice is a product decision, not a claim that Ubuntu outperforms Alpine across workloads.

## 10. Limitations

This was a single-device, non-randomized field experiment. The comparison lacks a matched headless reference, controlled battery state, a common application workload, long-duration testing and valid temperature or energy telemetry. The running renderer was software. The reference tree described a disabled GPU node with G3D clock and power dependencies that were incomplete in the port. [Panfrost support][panfrost] must be verified with the actual board description, power sequencing and buffer exchange.

An authenticated USB SSH session succeeded, but one repeat attempt timed out. The development account has passwordless administrative access and automatic graphical login. This is a physical-access risk. Production credentials and unattended deployment were outside the experiment. No full-device recovery, complete firmware validation, cellular service, camera, audio, GNSS, suspend, charging or USB host result is inferred from this work.

## 11. Reproducibility

### 11.1 Source and artifact identifiers

The following identifiers refer to immutable source revisions or recorded SHA-256 digests. The original host was x86-64 Linux. Relevant tools included Clang/LLD 23.1.5, rustc 1.100.1, Cargo with locked vendored dependencies, QEMU user-mode, Podman, kmod, cpio, GNU tar, e2fsprogs, libarchive and GnuPG.

| Input | Revision or SHA-256 |
|---|---|
| [Kernel tree][kernel], Samsung DT tag samsung-dt64-7.5 | 9fc107eb98607171cc06f6a0cc429c73ed285e33, kernel 7.4.0-rc1 |
| [Reference tree][reference] | fc00f9f2fad40220e00073549b8c1ff10a01cdad |
| Reference archive | 47876e84cdd32223465ef86511554f011ad0f003cc8022ea554f8afcf595db08 |
| FTS1BA90A source | ef9abbaa7d73b80b8b297617284a806405f0080c081d04e7d192f0296d2777d8 |
| [uniLoader][loader], gta3xl_defconfig | b562da46f625979f91ef2cd30242d90721d0d185 |
| [AOSP mkbootimg][aosp] | d2bb0af5ba6d3198a3e99529c97eda1be0b5a093 |
| [Heimdall][heimdall] | 3997d5cc607e6c603c6e7c0d07e42e9868c62af2 |
| Private SCSC patch | d5dab25926689a5e8c688607a143f44c7c5d779f5e6ec860679789e793afe36c |
| Ubuntu Base 26.04.1 ARM64 | 5a1906794ced63a71a8119c3f211ef5f0bbe0a243001b4bbd41fdf80c5b219fd |
| [Niri 26.04][niri] | 8ed0da44d974c32c6877d2f4630c314da0717ecb |
| [Smithay][smithay] | ff5fa7df392cecfba049ffed55cdaa4e98a8e7ef |
| First native RAM BOOT | cad4a00e001a03c4af6851538669131ebe648b6c45d2f4af4bee9c02537e22b5 |
| Last Alpine reference BOOT | f26f52c4072b2f97fb89e9dbb3b30bd219659a087a46dc024e2de6ee38cb098e |
| Ubuntu console BOOT | 67a3570c6a2ba13a4ed32fb8f3ac5d8d24685b116d4913eb510baa1add9137f8 |
| Verified Ubuntu graphical BOOT | d988a088fc551ddfa9b638551a6a11833dc3098136f8c8c3d4c0d283e02492a4 |
| Niri executable on device | d1d2af577ba77dc8350388d26d4d54e4fa5809beaaed5eb8927566d762781884 |
| systemd executable on device | fe6641f80f88837df43069f0fa00efe7dad5a4d8e1ec914b3d6987be68a5fe53 |
| Three-layer keyboard session configuration | c257ce9d38b7e65fc234e09fe221ff4c4c91be035e323bce5dca5bae87d05d7d |

### 11.2 Reconstruction and verification

1. Use the [input manifest](../boot/inputs.sha256), [patch provenance](../patches/README.md) and [build instructions](../README.md). Check the Ubuntu CD signing fingerprint 843938DF228D22F7B3742BC0D94AA3F0EFE21092. Kernel compilation uses a minimal seed and an explicit board fragment. Verify the generated configuration before packaging.
2. Build ARM64 packages in the isolated root and cross-compile the patched compositor from the vendored release. The observed root used glibc 2.43, systemd 259.9, APT 3.2.0, Foot 1.25.0 and wvkbd 0.15. Compare with the [observed 231-package inventory](../boot/rootfs/baseline.tsv). APT indexes evolve. The inventory records installed versions without guaranteeing continued availability.
3. Preserve the boot image, matching root archive and keys privately. The tested Ubuntu BOOT still used an Alpine-derived early userspace before switching to Ubuntu. The consolidated build now uses Ubuntu busybox-static and util-linux blkid. The original keyboard settings were updated on the running device. The new build includes those settings from the outset. Consequently, the tested BOOT hash identifies an archived artifact, not an expected hash for a fresh build.
4. On an authorized test unit, check the root source, PID 1, live BOOT digest, wireless association, DHCP, name resolution, package signature verification, compositor output, keyboard layers and a normal restart. Repeat [resource sampling](../boot/measure) under matched conditions. Independently validate input latency and report actual frame times when available.

The public tree contains the build logic and measurements. It omits network settings, unique device identifiers, private keys, raw logs, firmware and a driver patch with unresolved redistribution rights. A public checkout alone cannot reproduce internal Wi-Fi. Twelve SCSC paths were compared with the Android reference, with one matching blob and eleven differences. Directory-level licensing and module declarations did not resolve the individual file notices. The restricted patch remains a separately verified input.

### 11.3 Post-experiment integration check

A host reconstruction produced the same 231 package versions, final kernel configuration, board DTB, installed modules, firmware, systemd executable and keyboard configuration as the archived reference. The kernel Image and Niri executable differed at the byte level. The rebuilt BOOT used different early userspace tools. Both root archives were unpacked and their Niri configurations validated using AArch64 user-mode emulation. The rebuilt BOOT was never used for the measurements above. The running device subsequently showed two additional packages, btop 1.4.6-2 and nano 8.7.1-1ubuntu0.1. A second SSH check over USB and Wi-Fi confirmed the recorded graphical BOOT and compositor digests.

The public [renderer patch](../patches/niri-software.patch) has SHA-256 d97bb45d9cae82f533974a4935eb5db54ce6a932da733b8304441d1dc69a23bc. The board DTB digest was 19f803016fdb853de9be75563a385abb15adb0cc9d11efc9ac203ac1a97b55fc. The kernel configuration digest was b640b1fc59a2536458261e81dca463d6a0f84e01db03c6edc1eeb9c7bee4f890. These checks do not establish binary reproducibility or an end-to-end recovery test.

### 11.4 Follow-up on 16 December 2026

In [Stage 6](stage-6.md), the rebuilt kernel and root archive ran on the same board after a repack that changed USB handling and selected a separate directory on the existing ext4 filesystem. The full BOOT digest and 231 package versions matched on two boots. A normal restart returned to Niri. The owner confirmed touch entry and deletion in English and Persian. The independent RAM environment verified both archives. Restoring the previous BOOT was tested with an intact root. Complete device recovery and the later console profile remain untested on hardware. The earlier measurements describe the earlier installation.

## 12. Future work

Repeat installation from a fresh host and validate recovery from root filesystem loss. Measure idle and interactive power before and after each graphics change. Validate the GPU power domain and clocks, exercise Mesa with real render nodes and repeat the session with unmodified Niri. Check rapid input, Persian text shaping and session recovery under load. Validate cold headless boot, peripherals and power management before expanding into multimedia and cellular services.

## 13. Conclusion

One SM-T515 completed an independent Ubuntu boot and a restart into a native Niri session with internal storage, Wi-Fi and package installation. The measurements support continued development within the available memory budget. The main open question is whether the graphics path can meet sustained responsiveness and energy requirements without maintaining a downstream software-rendering exception.

## References

- Board and kernel sources: [Samsung tree][kernel], [USB series][usb], [board series][board], [T510 packaging][recipe], [reference kernel][reference], [Android kernel][android], [FVP][fvp], [Wi-Fi comparison][fw].
- Boot and recovery: [uniLoader][loader], [AOSP mkbootimg][aosp], [Heimdall][heimdall], [Android Verified Boot](https://android.googlesource.com/platform/external/avb/+/refs/heads/main/README.md).
- Userspace and timing: [Ubuntu Base][base], [systemd-analyze][time], [Linux proc documentation](https://docs.kernel.org/filesystems/proc.html).
- Graphics: [DRM/KMS][kms], [Mesa LLVMpipe][mesa], [Panfrost][panfrost], [Niri source][niri], [TTY renderer selection][guard], [Smithay][smithay].

[kernel]: https://kernel.googlesource.com/pub/scm/linux/kernel/git/krzk/linux/+/9fc107eb98607171cc06f6a0cc429c73ed285e33/
[usb]: https://lore.kernel.org/lkml/20261125145458.2594179-1-virag.david003%40gmail.com/
[board]: https://lkml.indiana.edu/hypermail/linux/kernel/2611.3/05370.html
[recipe]: https://github.com/Mollomm1/pmaports/blob/5e2d072c0efdf8cb4c431350d2d352e0b8e37518/device/testing/linux-samsung-gta3xlwifi/APKBUILD
[reference]: https://github.com/Mollomm1/linux-exynos7885/tree/fc00f9f2fad40220e00073549b8c1ff10a01cdad
[android]: https://github.com/samsung-exynos7904-devs/android_kernel_samsung_gta3xl/tree/03c5c9aa790ef39b88b25f37182404b64dc64246
[fvp]: https://github.com/samsung-exynos7904-devs/android_kernel_samsung_gta3xl/blob/03c5c9aa790ef39b88b25f37182404b64dc64246/firmware/exynos7885_acpm_fvp.fw
[fw]: https://github.com/Hedwig7s/firmware-samsung-gta3xlwifi/tree/17c9677aece174b91e4d28cd9c2dd30578b70e4f/etc/wifi
[loader]: https://github.com/ivoszbg/uniLoader/tree/b562da46f625979f91ef2cd30242d90721d0d185
[aosp]: https://android.googlesource.com/platform/system/tools/mkbootimg/+/d2bb0af5ba6d3198a3e99529c97eda1be0b5a093/
[heimdall]: https://github.com/Benjamin-Dobell/Heimdall/tree/3997d5cc607e6c603c6e7c0d07e42e9868c62af2
[base]: https://cdimage.ubuntu.com/ubuntu-base/releases/26.04/release/
[time]: https://www.freedesktop.org/software/systemd/man/latest/systemd-analyze.html
[kms]: https://docs.kernel.org/gpu/drm-kms.html
[mesa]: https://docs.mesa3d.org/drivers/llvmpipe.html
[panfrost]: https://docs.mesa3d.org/drivers/panfrost.html
[niri]: https://github.com/niri-wm/niri/tree/8ed0da44d974c32c6877d2f4630c314da0717ecb
[guard]: https://github.com/niri-wm/niri/blob/8ed0da44d974c32c6877d2f4630c314da0717ecb/src/backend/tty.rs#L784-L790
[smithay]: https://github.com/Smithay/smithay/tree/ff5fa7df392cecfba049ffed55cdaa4e98a8e7ef
