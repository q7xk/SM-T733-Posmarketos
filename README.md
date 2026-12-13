# postmarketOS for the Samsung Galaxy Tab S7 FE Wi-Fi (SM-T733)

A reproducible, source-verified port of postmarketOS to `gts7fewifi`, with
KDE Plasma Mobile as the primary UI and Phosh as an alternative.

> [!WARNING]
> **Work in progress — not ready for daily use.** Nothing here has been
> flashed or tested on hardware. Do not install it unless you understand the
> risks and have a reliable recovery method.
>
> **Hardware status: UNTESTED.** Nothing in this repository has been booted on
> a real SM-T733. The kernel, device tree and package sources were verified by
> downloading them, checking their pinned SHA-512 hashes, applying every patch
> and compiling the DTBs on an x86_64 host. Boot, display, touch, Wi-Fi,
> Bluetooth, audio, suspend and installation still require testing on hardware.
> See [docs/06-compatibility.md](docs/06-compatibility.md).

## What is in the box

| Path | Purpose |
| --- | --- |
| `packaging/device-samsung-gts7fewifi/` | pmaports device package (deviceinfo, cmdline, Phosh config) |
| `packaging/linux-samsung-gts7fewifi/` | Mainline Linux 7.2.2 kernel package + 18 patches + DTS |
| `packaging/firmware-samsung-gts7fewifi/` | WPSS, ADSP and FT8203 touch firmware from the stock dump |
| `scripts/` | Host check, pinned pmbootstrap/pmaports setup, build, Odin tar, TWRP ZIP wrapper, source verification |
| `installer/twrp/` | Guarded TWRP sideload wrapper |
| `docs/` | Research, boot chain, build, install, recovery, compatibility, known issues |

## Quick start

```sh
# 1. Check the host (read-only)
scripts/00-check-host.sh

# 2. Install a pinned pmbootstrap in build/venv
scripts/10-setup-pmbootstrap.sh

# 3. Create build/pmaports with the three local packages
scripts/20-prepare-pmaports.sh

# 4. Build rootfs + stock recovery ZIP (needs sudo for chroots)
scripts/30-build.sh

# 5. Create a Download Mode tar (boot + vendor_boot only)
scripts/40-make-odin-tar.sh

# 6. Create the guarded TWRP sideload ZIP
scripts/50-patch-recovery-zip.sh

# 7. Verify every source hash (and optionally rebuild DTBs)
scripts/90-verify-sources.py --apply
```

The build produces `build/out/pmos-samsung-gts7fewifi.zip`,
`build/out/pmos-samsung-gts7fewifi-twrp.zip` and
`build/out/odin/samsung-gts7fewifi-odin.tar`.

## The one thing you must understand

This device uses **Android GKI boot header v3**. The kernel is in `boot.img`,
but the initramfs and the device tree are in `vendor_boot.img`. Flashing only
`boot.img` (what the stock postmarketOS recovery installer does) cannot boot.
This port therefore:

* disables DPMS/suspend and handles the shared power/volume key with a
  backlight-only daemon (see [docs/10-panel-and-keys.md](docs/10-panel-and-keys.md)),
* builds both images with `boot-deploy` (header v3 is supported there),
* flashes both in the guarded TWRP ZIP,
* creates an Odin tar with both images.

The stock recovery installer repartitions `userdata` and **destroys Android
userdata**. There is no tested non-destructive dual-boot layout for this
device. The wrapper refuses to run without a confirmation file.

## Sources and attribution

This is a new port, not official postmarketOS support. It is based on the
out-of-tree work of Daniel Ha (`DH0516`) and the mainline SM7325 community:

* Port packages: <https://gitlab.nura.eco/DH0516/pmaports> branch
  `add-samsung-gts7fewifi-mainline`
* Kernel: <https://github.com/sc7280-mainline/linux> tag `v7.2.2-sc7280`
* Wiki notes: <https://wiki.nura.eco/wiki/Samsung_Galaxy_Tab_S7_FE_Wi-Fi_(samsung-gts7fewifi)>
* Downstream fallback kernel: <https://github.com/Bush-cat/android_kernel_samsung_sm7325>
  branch `lineage-22.1-gts7fewifi`
* TWRP device tree: <https://github.com/Bush-cat/android_device_samsung_gts7fewifi-twrp>

See [docs/01-research.md](docs/01-research.md) for the evidence trail and
[docs/09-verification-log.md](docs/09-verification-log.md) for what was
actually executed on this host.

## Safety

Read [docs/04-install-internal-storage.md](docs/04-install-internal-storage.md)
and [docs/08-recovery.md](docs/08-recovery.md) before flashing. Back up
`boot`, `vendor_boot`, `dtbo`, `persist`, `efs` and your data first. Never
flash a PIT, bootloader or stock firmware automatically.
