# Known issues and design constraints

## 1. Upstream-reported hardware issues

These come from the out-of-tree port's wiki and are **not independently
reproduced** here:

| Issue | Impact | Workaround |
| --- | --- | --- |
| Suspend causes a reboot | Battery drain, lost session | **Mitigated (untested):** `powerdevilrc` disables all automatic suspend (`AutoSuspendAction=0`, huge timeouts) |
| Any `FBIOBLANK` / DPMS event kills the panel until reboot | Blanking the screen can make it unusable | **Mitigated (untested):** `powerdevilrc` disables idle blank/dim/lock-before-blank; screen off is backlight-only via the key daemon |
| Power key shares an input line with volume-down | Wrong key events / hard to wake | **Mitigated (untested):** `gts7fewifi-pon` grabs raw `qpnp_pon`, short press toggles backlight, long press powers off, volume-down is re-emitted by uinput; udev hides the raw node from libinput |
| SDE shutdown panic | `poweroff` may panic | No fix upstream; long power press calls `poweroff`. Reboot instead if it panics |
| Panel driver is new | Artifacts/blank on mode changes | Test mode setting; report logs |

The wiki page (read 2026-12-13) documents the exact upstream workarounds this
port now ships:

* "Never use DPMS/FBIOBLANK ... Idle blank, lockscreen and gsd-power blank are
  all disabled. Screen off is done by setting backlight brightness to 0."
* "qpnp_pon reports both POWER and VOLUMEDOWN with no scancodes, so it can't be
  filtered with hwdb. The port hides it from libinput and uses a daemon that
  reads the raw node: short press toggles backlight, long press powers off, and
  volume-down is re-emitted via uinput."

Our implementation follows that design. **It has not been run on hardware**;
the wiki tested the downstream 5.4 kernel, while this port uses mainline 7.2.2.
If a press produces unexpected events, stop the daemon
(`rc-service gts7fewifi-pon stop`) to restore libinput handling.

<https://wiki.nura.eco/wiki/Samsung_Galaxy_Tab_S7_FE_Wi-Fi_(samsung-gts7fewifi)>

## 2. Port-specific issues

### Header v3 is easy to get wrong

`boot.img` and `vendor_boot.img` must be from the same build. The stock
recovery installer flashes only `boot.img`; the wrapper and Odin tar fix that.
Do not mix a pmOS `boot.img` with a stock `vendor_boot.img` or vice versa.

### `vendor_boot` write is not a standard TWRP action

TWRP exposes the partition, but there is no UI button for "flash vendor_boot".
The wrapper uses `dd`. Some TWRP builds restrict writes to `boot`/`recovery`;
if `dd` fails, restore from the backup and use Odin.

### The wrapper is not signed

TWRP must have zip signature verification disabled. The stock postmarketOS
installer ZIP is also unsigned.

### Userdata destruction

The stock installer's `parted mktable msdos` inside `userdata` is unchanged.
There is no tested dual-boot layout. Do not expect Android to survive.

### Firmware dump URL migration

The upstream firmware APKBUILD used GitLab raw URLs that now 404. This repo
uses the cgit `plain/<path>?id=<commit>` endpoint and re-verifies every hash.
If the host changes again, update `scripts/90-verify-sources.py` and the
firmware APKBUILD together.

### Missing `bc` in the upstream kernel package

The original APKBUILD omitted `bc`, which `kernel/time/timeconst.bc` needs.
This repo adds it. A clean build fails without it.

### `soc-qcom` pulls modem helpers

The device is Wi-Fi-only, but the generic `soc-qcom` package installs modem
services. They are harmless but unnecessary. A future `soc-qcom-sm7325`
package could trim this.

### Plasma Mobile scaling

The panel is 2560×1600 at 12.4" (~243 PPI). Plasma Mobile does not
automatically pick 2× scaling on all builds. Set it manually in Settings. Do
not export a global `QT_SCALE_FACTOR`; the shell and apps will double-scale.

## 3. Downstream kernel fallback

If mainline proves unusable, the verified downstream tree is:

* <https://github.com/Bush-cat/android_kernel_samsung_sm7325>
  branch `lineage-22.1-gts7fewifi`
* Linux 5.4.254-qgki, config
  `arch/arm64/configs/vendor/lineage-gts7fewifi_defconfig`
* Device DTS
  `arch/arm64/boot/dts/samsung/gts7/gts7fewifi/gts7fewifi_eur_open_w00_r02.dts`
* TWRP tree:
  <https://github.com/Bush-cat/android_device_samsung_gts7fewifi-twrp>

This path requires:

* Samsung's GKI module set (`modules.load` order matters),
* a vendor_boot ramdisk built from the downstream modules,
* the Samsung `sec_*` touch/audio/battery drivers,
* more invasive packaging.

It is not packaged here because the mainline port already exists and is
smaller to maintain. The downstream tree remains the fallback if mainline
display/audio cannot be stabilized.

## 4. Not attempted

* Bootloader unlock automation.
* PIT or stock firmware flashing.
* Non-destructive dual boot.
* Full-disk encryption validation.
* Modem/cellular (hardware absent).
* Camera userspace.
* Upstream pmaports merge (needs hardware validation first).
