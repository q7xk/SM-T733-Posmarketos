# Phase report

This is the running report requested for each phase. "Done" means the work is
present and source-verified; it does **not** mean hardware-validated.

## Phase 1 — Research and feasibility

**Completed**

* Verified SM-T733 hardware, codename, SoC, display, touch, storage.
* Confirmed no official `device-samsung-gts7fewifi` package; found the real
  out-of-tree `DH0516` branch and the Nura wiki.
* Verified GKI header v3, partition sizes, boot chain and the mandatory
  `vendor_boot.img`.
* Established that the stock recovery installer is destructive and flashes
  only `boot.img`.
* Chose mainline 7.2.2 over the downstream 5.4 tree, with reasons.

**Files**

`docs/01-research.md`, `docs/02-partitions-bootchain.md`,
`docs/06-compatibility.md`.

**Unresolved**

No hardware; upstream suspend/DPMS/power-key/shutdown issues. Panel/key
mitigations were later added in Phase 9 (see below).

**Commands**

```sh
git ls-remote … ; pmbootstrap bootimg_analyze … ; sha512sum …
```

## Phase 2 — Reproducible build environment

**Completed**

* Pinned pmbootstrap and pmaports commits in `scripts/common.sh`.
* Added host check, setup, and pmaports staging scripts.
* Documented that pmbootstrap needs sudo and why the local environment could
  not run a chroot build.

**Files**

`scripts/00-check-host.sh`, `scripts/10-setup-pmbootstrap.sh`,
`scripts/20-prepare-pmaports.sh`, `docs/03-build.md`.

**Unresolved**

A full pmbootstrap run still needs a host with sudo (or a prepared build
machine).

## Phase 3 — pmaports packaging

**Completed**

* Device package: deviceinfo, kernel cmdline, NetworkManager usb0 rule, Phosh
  scaling, `android-tools-mkbootimg` dependency.
* Kernel package: mainline 7.2.2, 18 patches, config, stock vendor DTB,
  `bc` fix.
* Firmware package: WPSS, FT8203, ADSP; fixed the cgit URL migration.
* All source hashes re-verified.

**Files**

`packaging/*/APKBUILD`, `packaging/linux-…/*.patch`,
`packaging/linux-…/config-…`, `packaging/linux-…/sboot-vendor-boot.dtb`.

**Unresolved**

Package build through abuild/pmbootstrap has not run (sudo).

## Phase 4 — Kernel and boot images

**Completed**

* All patches apply cleanly to `v7.2.2-sc7280`.
* `olddefconfig` + `dtbs` produce the device DTB.
* Full kernel build attempted; see `docs/09-verification-log.md`.
* Documented the two-DTB design (mainline DTB built-in, stock DTB in
  `vendor_boot`).
* Wrote image-size and header-version checks.

**Files**

`scripts/90-verify-sources.py`, `docs/02-partitions-bootchain.md`,
`docs/09-verification-log.md`.

**Verified.** Full kernel build succeeded on the host.

## Phase 5 — Rootfs and images

**Completed**

* `scripts/30-build.sh` drives a pinned pmbootstrap build with
  `--recovery-install-partition userdata`.
* `scripts/40-make-odin-tar.sh` extracts `boot.img` + `vendor_boot.img` and
  creates the Odin tar.
* `scripts/50-patch-recovery-zip.sh` injects the guarded wrapper and
  `vendor_boot.img` into the stock ZIP.

**Files**

`scripts/30-build.sh`, `scripts/40-make-odin-tar.sh`,
`scripts/50-patch-recovery-zip.sh`.

**Unresolved**

No real rootfs/ZIP was built; no device.

## Phase 6 — Installer safety

**Completed**

* Model check, confirmation file, free-space check, backups of
  `boot`/`vendor_boot`/`dtbo`, header/size checks, rollback on installer
  failure.
* Documented the destructive `userdata` repartition and the lack of
  non-destructive dual boot.

**Files**

`installer/twrp/update-binary`, `docs/04-install-internal-storage.md`,
`docs/05-twrp-sideload.md`, `docs/08-recovery.md`.

**Unresolved**

TWRP `dd` to `vendor_boot` and the rollback path are untested on hardware.

## Phase 7 — Documentation and attribution

**Completed**

* README, research, boot chain, build, install, TWRP, compatibility, known
  issues, recovery, verification log, third-party notices.
* Clear separation of verified facts and upstream claims.

**Files**

`README.md`, `docs/*`, `NOTICE.md`, `LICENSE`.

## Phase 8 — Hardware validation

**Blocked**

No SM-T733 was available. Nothing has been booted, flashed or measured. The
compatibility matrix intentionally marks every hardware feature **untested**.

To unblock: run the acceptance test in `docs/06-compatibility.md`, capture
`dmesg`, and update the matrix with real results.

## Phase 9 — Panel and key mitigations (2026-12-13)

**Completed**

* Read the upstream wiki with the browser and extracted its exact workarounds.
* Added `powerdevilrc` disabling DPMS blank, dimming, lock-before-blank and
  auto-suspend for all power profiles.
* Added a udev rule hiding `qpnp_pon` from libinput.
* Added `gts7fewifi-pon` (py3-evdev daemon) with short-press backlight toggle,
  long-press poweroff and uinput re-emission of volume-down.
* Added OpenRC/systemd units and automatic enabling; documented everything in
  `docs/10-panel-and-keys.md`.

**Files**

`packaging/device-samsung-gts7fewifi/{powerdevilrc,91-gts7fewifi-pon.rules,
gts7fewifi-pon.py,gts7fewifi-pon.initd,gts7fewifi-pon.service,
device-samsung-gts7fewifi.post-install,APKBUILD}`, `docs/10-panel-and-keys.md`.

**Unresolved**

Not hardware-tested. The SDE shutdown panic has no upstream fix.
