# Installing to internal storage

## 0. Read this first

* **Android userdata will be destroyed.** The installer creates a new msdos
  table inside `userdata`. Photos, apps, encryption keys and Android settings
  are gone.
* This procedure is **untested on SM-T733 hardware**.
* You need an **unlocked bootloader**, a working **TWRP** recovery, and a
  **microSD card** for boot-chain backups. The wrapper refuses `/sdcard` as a
  backup target because `/sdcard` lives in `userdata` and is destroyed by the
  installer.
* Charge the tablet to at least 60 %. Do not let it sleep or disconnect.
* Never flash a PIT, bootloader, `persist`, `efs` or stock firmware from these
  scripts. They do not do that, and you should not add it.

If any of these are not true, stop.

## 1. Prepare the artifacts

On the host:

```sh
scripts/30-build.sh
scripts/40-make-odin-tar.sh
scripts/50-patch-recovery-zip.sh
```

You get:

```
build/out/pmos-samsung-gts7fewifi-twrp.zip
build/out/odin/samsung-gts7fewifi-odin.tar
build/out/odin/boot.img
build/out/odin/vendor_boot.img
```

Copy the TWRP ZIP and (optionally) the Odin tar to the microSD card.

## 2. Back up the boot chain and sensitive partitions

Boot TWRP, connect USB, and run on the host:

```sh
mkdir -p backup-$(date +%Y%m%d)
for p in boot vendor_boot dtbo persist efs modem; do
  adb shell "dd if=/dev/block/by-name/$p of=/external_sd/backup-$p.img bs=1M" || true
done
adb pull /external_sd/backup-boot.img       backup-$(date +%Y%m%d)/
adb pull /external_sd/backup-vendor_boot.img backup-$(date +%Y%m%d)/
adb pull /external_sd/backup-dtbo.img       backup-$(date +%Y%m%d)/
```

Adjust the destination if your TWRP mounts the card at `/sdcard` or
`/external_sd`. Verify the images are non-zero:

```sh
ls -l backup-*/boot.img backup-*/vendor_boot.img backup-*/dtbo.img
```

`persist`, `efs` and `modem` are device-specific; back them up if TWRP exposes
them. They are not touched by this port, but they are hard to recover.

## 3. Create the confirmation file

The wrapper refuses to touch any partition without this file:

```sh
printf 'SM-T733\n' > /tmp/pmos-install.confirm
adb push /tmp/pmos-install.confirm /sdcard/pmos-install.confirm
```

The file must contain exactly `SM-T733` on its own line. It can also live on
`/external_sd/pmos-install.confirm`. Remove it after installation.

## 4. Flash with TWRP sideload (primary path)

1. In TWRP: **Wipe → Format Data** is *not* required; the installer does its
   own partitioning. Do not wipe `super`, `boot` or `vendor_boot` manually.
2. In TWRP: **Advanced → ADB Sideload**, swipe to start.
3. On the host:

```sh
adb sideload build/out/pmos-samsung-gts7fewifi-twrp.zip
```

4. Watch the TWRP log. The wrapper prints:

```
Backing up boot, vendor_boot and dtbo to /external_sd/pmos-backup-…
Starting postmarketOS installer (userdata will be repartitioned)
Flashing vendor_boot.img (… bytes)
```

5. If the stock installer fails, the wrapper restores `boot` and
   `vendor_boot` from the backup and prints the path. The device should still
   boot Android/TWRP. Check `/tmp/postmarketos/pmos.log` in TWRP.

## 5. Flash the boot chain with Odin (secondary path)

Use this to update `boot` + `vendor_boot` after the rootfs exists, or to
recover a boot-chain mismatch. It does **not** install the rootfs.

1. Power off completely. Hold **Volume Up + Volume Down** and connect the USB
   cable to a PC. At the warning screen press **Volume Up** to enter Download
   Mode (verified from the SM-T733 wiki; Volume Down + Power is wrong here).
2. On the host:

```sh
odin4 -a build/out/odin/samsung-gts7fewifi-odin.tar
```

3. Wait for `PASS`, then reboot.

If `odin4` is not installed, use the official Samsung Windows tool or a
trusted Linux build. Do not use a random binary.

## 6. First boot

* The first boot can take several minutes (filesystem resize, SSH keys,
  Plasma Mobile first-run).
* If the screen stays black, connect USB and check `dmesg`/SSH. See
  [docs/06-compatibility.md](06-compatibility.md).
* Default user: `pmos` (or the name chosen during `pmbootstrap init`).
* SSH: `ssh pmos@172.16.42.1` over USB, if the USB network comes up.
* Plasma Mobile scaling: set the display scale to **2** in Settings on first
  boot.

## 7. If it does not boot

1. Boot TWRP.
2. Restore `boot` and `vendor_boot` from `pmos-backup-…`:

```sh
adb shell "dd if=/external_sd/pmos-backup-YYYYmmdd-HHMMSS/boot.img of=/dev/block/by-name/boot bs=1M"
adb shell "dd if=/external_sd/pmos-backup-YYYYmmdd-HHMMSS/vendor_boot.img of=/dev/block/by-name/vendor_boot bs=1M"
```

3. Reboot to Android/TWRP.
4. If userdata was already repartitioned, Android will not come back without
   a full stock firmware flash (not provided here). The boot-chain backup only
   restores bootability, not your data.

## 8. Uninstall / revert

There is no supported uninstaller. To return to Android you must flash stock
firmware for SM-T733 with Odin, which restores the partition table and wipes
everything. The boot-chain backups are not a substitute for a stock firmware
package.
