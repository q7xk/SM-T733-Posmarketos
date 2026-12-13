# Compatibility matrix

> **No item has been tested on SM-T733 hardware by this repository.** The
> "upstream claim" column reports what the out-of-tree port's wiki says. It is
> not a guarantee and may refer to a different kernel build.

Status values: **verified** (reproduced on the host), **untested** (no
hardware run), **partial/broken** (reported by upstream or structurally
limited), **N/A** (hardware not present).

| Feature | Status | Evidence / notes |
| --- | --- | --- |
| Source hashes | verified | `scripts/90-verify-sources.py`, all SHA-512 match |
| Patch application | verified | all 18 patches apply to 7.2.2-sc7280 |
| DTB compilation | verified | `sm7325-samsung-gts7fewifi.dtb` built |
| Full kernel build | see log | [docs/09-verification-log.md](09-verification-log.md) |
| pmbootstrap package build | untested | requires sudo/chroots |
| Boot / initramfs | untested | header v3 requires boot + vendor_boot |
| Display (DSI panel) | untested | upstream: partial; panel works, DPMS/blank kills it |
| Touch (FT8203) | untested | upstream: working |
| S Pen (W9021) | untested | upstream: working |
| Wi-Fi (WCN6750 / ath11k) | untested | upstream: working; firmware package includes WPSS |
| Bluetooth (WCN6750) | untested | upstream: working |
| Audio (CS35L45 + SM5714) | untested | upstream: working; several patches in package |
| 3D / GPU (Adreno 642L) | untested | upstream: working |
| Suspend / resume | mitigation, untested | `powerdevilrc` disables auto-suspend; upstream reported reboots |
| Panel blank / DPMS | mitigation, untested | DPMS/blank disabled; screen off via backlight=0 |
| Power / volume keys | mitigation, untested | `gts7fewifi-pon` grabs `qpnp_pon` and re-emits volume-down via uinput |
| Shutdown | untested | upstream: SDE shutdown panic possible |
| Charging / fuel gauge | untested | SM5714 driver patched |
| USB peripheral / SSH | untested | USB network expected |
| microSD | untested | kernel has SD slot quirks patch |
| Camera | untested | IMX355 node present; no userspace validation |
| Cellular modem | N/A | Wi-Fi-only SM-T733 |
| Full-disk encryption | untested | installer supports `--fde`; not tried here |
| Plasma Mobile | untested | UI package selection + scale=2 instructions |
| Phosh | untested | `phoc.ini` scale=2 subpackage |
| TWRP sideload wrapper | untested | syntax-checked, image checks exercised |
| Odin tar | untested | header magic/size checks on host |

## How to update this table

When hardware becomes available, record for each item:

* exact build commit / ZIP hash,
* `dmesg` excerpt or screenshot,
* whether the result survives suspend/reboot,
* the test command.

Do not change **untested** to **working** based on a single successful boot.
Display and suspend regressions in particular need a reboot cycle.

## Known-good minimum acceptance test

1. Device boots to a console or Plasma Mobile without a black panel.
2. Touch input moves the pointer / opens apps.
3. Wi-Fi scans and connects; SSH over USB works.
4. Audio plays through the speakers; headphones switch.
5. `poweroff` and `reboot` complete without a kernel panic.
6. Suspend/resume does not reboot (currently expected to fail).
7. TWRP restore of `boot` + `vendor_boot` returns the device to a bootable
   state.
