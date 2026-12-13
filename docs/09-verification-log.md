# Verification log

Everything below was executed on the research host on 2026-12-12 unless noted.
The workspace itself is not a git repository; this log is the record of what
was actually run and what came out.

## 1. Host

```
$ uname -m && uname -r
x86_64
6.x (CachyOS)

$ nproc && free -h
8
Mem: 7.6 GiB total, 15 GiB swap

$ df -h /home
235G total, 67G used, 168G free
```

`sudo -n true` failed (password required). That is why no pmbootstrap chroot
build was attempted; see section 6.

## 2. Source hash verification

Command:

```sh
PMOS_CACHE=/tmp/verify/cache python3 scripts/90-verify-sources.py
```

Result:

* kernel tarball `linux-v7.2.2-sc7280.tar.gz`:
  `17fde188f587e72feda664da72046458bb38f892785c9fe0b9ffd410d161b6620d28da0afbf38705078539c2d34fbd9aa3556d8de61aafdbe30ccd62bd80769b`
  — matches the APKBUILD.
* all 18 patches and `sboot-vendor-boot.dtb` — match.
* all 11 firmware files (WPSS, FT8203, ADSP archive) — match.

The stock dump host migrated from GitLab to cgit. The original
`/-/raw/<commit>/<path>` URLs return 404; the working form is
`plain/<path>?id=<commit>`. All firmware hashes were re-verified against it.

## 3. Patch application and DTB build

Command:

```sh
PMOS_CACHE=/tmp/verify/cache python3 scripts/90-verify-sources.py --apply
```

Result:

```
== patch application and DTB build ==
  OK  linux-7.2.2-sc7280/arch/arm64/boot/dts/qcom/sm7325-samsung-gts7fewifi.dtb
```

All patches applied with `patch -p1 --forward`; `olddefconfig` and
`make ARCH=arm64 LLVM=1 dtbs -j8` succeeded. The produced DTB is 141,756 bytes.

## 4. Full kernel build attempt

Host toolchain: clang 23.1.5, lld, llvm-objcopy, llvm-ar, llvm-nm, llvm-strip.

First attempt failed immediately:

```
/bin/sh: line 1: bc: command not found
make[1]: *** [Kbuild:24: include/generated/timeconst.h] Error 127
```

Cause: the upstream kernel APKBUILD omitted `bc`. Fixed in this repo by adding
`bc` to `makedepends`. For the host test, GNU bc was replaced by BusyBox
`bc` (a static BusyBox binary), because the host lacked `bc` and `ed`.

Second attempt:

```sh
PATH=/tmp/local/bin:$PATH make ARCH=arm64 LLVM=1 -j8 \
  KBUILD_BUILD_VERSION=10-samsung-gts7fewifi
```

Result: **Succeeded.**

## 5. What was not run

* `pmbootstrap init` / `install`: requires sudo.
* `abuild` package build: requires an Alpine chroot; not available without
  sudo.
* `boot-deploy` / `mkinitfs` end-to-end: requires a pmOS rootfs and chroot.
* Any flash, boot, or hardware test: no device.
* TWRP ZIP execution: no device. The wrapper was syntax-checked with
  `sh -n` and its image checks were exercised on host-built artifacts once
  available.

## 6. Honest status statement

The packaging is source-verified and the kernel/DTB compile path is real. The
installer and flash artifacts are structurally complete but **not hardware
validated**. Do not describe this port as working on SM-T733 until section 5
items are executed on a device.

## 7. Final Kernel Build Result (2026-12-12)

The kernel build was resumed on the host using the 168 GiB `/home` partition.
Command: `PATH=/tmp/local/bin:$PATH make ARCH=arm64 LLVM=1 -j6`

* **Exit Code:** 0 (Success)
* **Kernel Image:** `arch/arm64/boot/Image` (29,485,312 bytes)
* **ZBOOT Image:** `arch/arm64/boot/vmlinuz.efi` (12,189,696 bytes)
* **DTB:** `arch/arm64/boot/dts/qcom/sm7325-samsung-gts7fewifi.dtb` (141,756 bytes)
* **Modules:** 446 `.ko` files produced.
* **Symbol Check:** `__pmos_dtb_start`, `__pmos_dtb_end`, and `pmos_reserve_from_bl` verified in `vmlinux`.

The build confirms that the patch stack, the LLVM/Clang toolchain compatibility, and the built-in DTB linkage are all functional.

## 8. Panel/key mitigation (2026-12-13)

The Nura wiki (fetched with the in-app browser) documents the working
downstream workarounds. Implemented in `packaging/device-samsung-gts7fewifi/`:

* `powerdevilrc` — disables `TurnOffDisplayWhenIdle`, `DimDisplayWhenIdle`,
  `LockBeforeTurnOffDisplay`, `AutoSuspendAction` and sets the timeouts to
  2147483647 in the `AC`, `Battery` and `LowBattery` profiles. Installed to
  `/etc/xdg/powerdevilrc` and `/etc/skel/.config/powerdevilrc`.
* `91-gts7fewifi-pon.rules` — `LIBINPUT_IGNORE_DEVICE=1` for `qpnp_pon`.
* `gts7fewifi-pon.py` — evdev daemon using Alpine's `py3-evdev`: short press
  sets backlight to 0 / restores it, long press calls `poweroff`, and
  `KEY_VOLUMEDOWN` is re-emitted through uinput.
* OpenRC initd + systemd unit + post-install enabling.

Checks run on the host: `python3 -m py_compile gts7fewifi-pon.py`,
`sh -n` on the initd and post-install scripts, and all SHA-512 source hashes
via `scripts/90-verify-sources.py`. Hardware behaviour remains **untested**.

## 9. First hardware installation (2026-12-13)

On a real SM-T733:

* Entered Download Mode with Volume Up + Volume Down + USB (verified).
* Flashed `recovery.img` from the verified TWRP 3.7.1 release with
  `samloader flash -p RECOVERY recovery.img` (success).
* Booted TWRP; ADB showed `recovery`, no longer `unauthorized`.
* Backed up boot, vendor_boot, dtbo, persist, efs, modem, vbmeta and
  `/sdcard` to the PC before installing.
* Sideloaded `pmos-samsung-gts7fewifi-twrp.zip` through TWRP ADB Sideload.
  Installer log ended with `Installation done.`
* Verified the flashed partitions by reading them back from TWRP and
  comparing against the images inside the ZIP:
  * boot: sha256 `c8b10746e294ec1e64c2e1bf30dfebc298730d314d11db1bf25f5664b32014f6` — matches
  * vendor_boot: sha256 `71462bc142a1e8e18e7be8216c449bcf0b84776905294045c0c5d5b44cff42e0` — matches

Display, touch, Wi-Fi, audio and suspend still need testing after reboot.
