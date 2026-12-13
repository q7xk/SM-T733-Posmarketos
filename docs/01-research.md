# Phase 1 — Research and feasibility report

Date: 2026-12-12
Device: Samsung Galaxy Tab S7 FE Wi-Fi, model SM-T733, codename `gts7fewifi`

This report records what was verified, how it was verified, and what remains
unproven. It deliberately separates **host-verified facts** from **upstream
claims** and **untested assumptions**.

## 1. Target hardware

| Item | Value | Evidence |
| --- | --- | --- |
| Model | SM-T733 (Wi-Fi only) | Samsung product name / LineageOS device tree |
| Codename | `gts7fewifi` | kernel DTS, TWRP tree, pmaports branch |
| Android product | `gts7fewifixx` | stock dump / LineageOS tree |
| SoC | Qualcomm SM7325 (Snapdragon 778G 5G), "Yupik" | kernel DTS compatible `qcom,sm7325`, stock DTB |
| CPU | 4× Cortex-A78 + 4× Cortex-A55 | SM7325 platform |
| GPU | Adreno 642L | SM7325 platform |
| Display | 12.4" TFT, 2560×1600 | LineageOS/TWRP device tree, DTS panel node |
| Panel/touch | Samsung `gts7fe-ft8203` panel; FocalTech FT8203 touch | `add-gts7fewifi-dts.patch`, stock dump firmware |
| Stylus | Wacom W9021 (S Pen) | DTS `wacom,w9021`, `gts7fewifi-w9021-pen.patch` |
| Audio | 2× Cirrus CS35L45 + SM5714 fuel gauge | DTS, kernel patches |
| RAM | 4 GB | device specification |
| Storage | 64 / 128 / 256 GB UFS 2.2 + microSD | device specification |
| Battery | 10,090 mAh | device specification |
| Shipped Android | 11 → 14 | Samsung firmware history |

The exact panel model string is not asserted here beyond the compatible
string used by the kernel (`samsung,gts7fe-ft8203`); the panel driver is a
mainline addition in `gts7fewifi-panel-ft8203.patch`.

## 2. Is there an existing postmarketOS port?

There is **no** `device-samsung-gts7fewifi` or `linux-samsung-gts7fewifi` in
the official pmaports tree at the pinned commit used by this repo. This is a
new port.

There is a real, out-of-tree port by Daniel Ha (`DH0516`) on the project's
GitLab:

* <https://gitlab.nura.eco/DH0516/pmaports> branch
  `add-samsung-gts7fewifi-mainline`, last commit
  `50c6db7a5d6ba4a4317f6550319418ff508df24b` (2026-10-04).
* It contains `device-samsung-gts7fewifi`, `linux-samsung-gts7fewifi` (mainline
  7.2.2) and `firmware-samsung-gts7fewifi`.

The wiki page below documents a related 5.4.254 downstream port and its known
issues:

* <https://wiki.nura.eco/wiki/Samsung_Galaxy_Tab_S7_FE_Wi-Fi_(samsung-gts7fewifi)>

Neither source is official postmarketOS support. This repository treats the
`DH0516` packages as the starting point, not as proof that the device works.

Note: on 2026-12-12 `gitlab.postmarketos.org` redirected to
`gitlab.nura.eco`; the package and wiki naming still uses postmarketOS.

## 3. Boot chain

The device uses **Android GKI boot header version 3** (verified in the TWRP
`BoardConfig.mk` and in the stock image sizes):

```
S-Boot (Samsung bootloader, locked/unlocked)
  └─ boot.img         header v3: kernel Image, cmdline, no initramfs
  └─ vendor_boot.img  header v3: initramfs (vendor_ramdisk) + DTB + cmdline
  └─ dtbo.img         board overlays (not modified by this port)
  └─ vbmeta.img       AVB metadata (must be disabled for custom boot)
```

Consequences:

1. **Both `boot.img` and `vendor_boot.img` must be flashed.** Flashing only
   `boot.img` leaves the stock initramfs in place and cannot boot pmOS.
2. `boot-deploy` (the tool behind `postmarketos-mkinitfs`) supports header v3
   and writes `vendor_boot.img` next to `boot.img` in `/boot`. The pinned
   pmaports ships `boot-deploy` 0.25.0; its `create_bootimg()` header 3/4 path
   was inspected and the 0.25.0 tarball SHA-512 matches the pmaports APKBUILD.
3. The mainline kernel **embeds its own DTB** into the kernel image via
   `gts7fewifi-builtin-dtb.patch` (`pmos_dtb.o`). The `vendor_boot.img` DTB is
   the **stock Samsung DTB** (`sboot-vendor-boot.dtb`), used by the bootloader
   and by the kernel's `pmos_reserve_from_bl()` reserved-memory handoff. This
   is intentional, not a packaging mistake.
4. Samsung devices do not expose fastboot. Flashing is done in Download Mode
   with Odin4 (primary) or heimdall (experimental). `pmbootstrap flasher`
   refuses header v3 with `heimdall-bootimg`; that is why this repo ships its
   own flashing scripts instead of relying on `pmbootstrap flasher`.

## 4. Partition map (verified sizes)

From `Bush-cat/android_device_samsung_gts7fewifi-twrp` `BoardConfig.mk` and
`recovery.fstab`:

| Partition | Size (bytes) | Size | Role |
| --- | ---: | ---: | --- |
| `boot` | 100,663,296 | 96 MiB | GKI v3 kernel |
| `vendor_boot` | 69,206,016 | 66 MiB | GKI v3 initramfs + DTB |
| `dtbo` | 25,165,824 | 24 MiB | board overlays |
| `recovery` | 101,584,896 | ~96.9 MiB | TWRP |
| `super` | 8,325,693,440 | ~7.75 GiB | dynamic system/vendor/product/odm |
| `userdata` | remainder | — | Android data; proposed pmOS rootfs |
| `metadata`, `misc`, `persist`, `efs`, `modem` | device-specific | — | not touched by this port |

The pmOS installer creates a nested **msdos** table inside `userdata`:
`pmOS_boot` (ext2/ext4, 256 MiB) + `pmOS_root` (ext4, rest). This is the
standard postmarketOS recovery-installer layout and it **destroys Android
userdata**.

## 5. Kernel choice

| Candidate | Status |
| --- | --- |
| Downstream Samsung 5.4.254-qgki (`Bush-cat/android_kernel_samsung_sm7325`, branch `lineage-22.1-gts7fewifi`) | Real, verified tree. Requires Samsung's GKI module set, vendor_boot packing and a large out-of-tree patch stack. Not packaged here. |
| Mainline 7.2.2 (`sc7280-mainline/linux`, tag `v7.2.2-sc7280`) + 18 patches | Chosen. Real package exists; every patch applies cleanly; DTB compiles; full kernel build attempted. |
| Generic ARM64 image | Rejected. Does not boot on this device and violates the requirement. |

The mainline choice is a deliberate deviation from the original
"downstream first" plan: a maintained mainline package with display, touch,
audio, Wi-Fi and GPU work already exists, while the downstream path would
require reconstructing Samsung's GKI module/vendor_boot pipeline. The
downstream tree remains documented as a fallback in
[docs/07-known-issues.md](07-known-issues.md).

## 6. Sideload / installer feasibility

| Path | Verdict |
| --- | --- |
| `pmbootstrap install --android-recovery-zip` | Works as designed: builds a TWRP ZIP with a chroot installer. It only flashes `boot.img` and repartitions `userdata`. |
| Stock ZIP on this device | **Insufficient**: no `vendor_boot.img` flash, so header v3 cannot boot. |
| Guarded TWRP ZIP (`scripts/50-patch-recovery-zip.sh`) | Implemented. Adds model check, confirmation file, backups, `vendor_boot` flash and rollback. **Untested on hardware.** |
| Odin tar (`scripts/40-make-odin-tar.sh`) | Implemented. Contains `boot.img` + `vendor_boot.img` only. **Untested on hardware.** |
| Non-destructive dual boot | **Not feasible** with the stock installer. Would need a custom rootfs location, bootloader support and a lot of testing. Not attempted. |

## 7. Source provenance (pinned)

| Source | Pin | Verified |
| --- | --- | --- |
| Kernel tarball | `v7.2.2-sc7280`, SHA-512 `17fde188…80769b` | downloaded, hash matches |
| 18 kernel patches | SHA-512 in `packaging/linux-…/APKBUILD` | all apply with `patch -p1` |
| Kernel config | SHA-512 `431f55bf…0902` | `olddefconfig` + `dtbs` succeeded |
| Stock vendor DTB | SHA-512 `b9e64e7a…e0e7b` | hash matches |
| Firmware dump | commit `165e766e…cd6f` | every file hash matches |
| ADSP/WPSS archive | commit `1ecfa9fe…94aa` | hash matches |
| pmbootstrap | `50ced16d…bbfd` (2026-12-02) | pinned by script |
| pmaports | `e29cf33e…075b` (2026-12-12) | pinned by script |

The stock dump host migrated from GitLab to cgit; the original
`/-/raw/<commit>/<path>` URLs in the upstream APKBUILD now return 404. This
port uses the working `plain/<path>?id=<commit>` form and re-verified all
hashes. See `docs/09-verification-log.md`.

## 8. Risks and unresolved issues

1. **No hardware access.** Nothing has been booted. Display, touch, Wi-Fi,
   Bluetooth, audio, suspend and the installer are unverified.
2. **Suspend/DPMS.** The wiki reports suspend reboots and that any
   `FBIOBLANK`/DPMS event kills the panel until reboot. This repo disables
   automatic blank/dim/suspend through `powerdevilrc` and handles screen off
   with backlight brightness 0. See [docs/10-panel-and-keys.md](10-panel-and-keys.md).
3. **Power key.** Reported to share an input line with volume-down; may need a
   userspace/input quirk.
4. **SDE shutdown panic.** Reported possible on shutdown; not addressed.
5. **AVB/vbmeta.** Custom boot requires a disabled/patched vbmeta. TWRP
   installations usually already have this; a stock device does not.
6. **Download Mode tools.** Heimdall support for SM7325 is unproven; Odin4 is
   the documented path. Neither is bundled here.
7. **Installer rollback.** The wrapper restores `boot`/`vendor_boot` if the
   stock installer returns non-zero, but it cannot roll back a repartitioned
   `userdata`. The backup is for the boot chain, not user data.
8. **soc-qcom dependency.** The device package pulls the generic `soc-qcom`
   package, which includes modem helpers. This is harmless on a Wi-Fi-only
   tablet but adds packages.

## 9. Phase 1 conclusion

The port is **buildable and structurally sound**, but **not hardware-proven**.
Mainline 7.2.2 with the verified patch stack is the right baseline. The
critical technical correction over the stock tooling is the mandatory
`vendor_boot.img` handling, which this repository implements for both TWRP and
Odin. Internal-storage installation is possible only by destroying Android
userdata; that must remain an explicit, confirmed action.
