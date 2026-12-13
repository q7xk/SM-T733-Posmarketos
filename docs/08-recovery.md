# Recovery and rollback

Keep a copy of this document and your backups off-device. A boot-chain backup
on the same partition you repartition is useless.

## 1. What to back up before installing

From TWRP, with a microSD card mounted:

```sh
for p in boot vendor_boot dtbo persist efs modem; do
  adb shell "dd if=/dev/block/by-name/$p of=/external_sd/backup-$p.img bs=1M"
done
```

Also back up:

* the stock `vbmeta.img` (if TWRP can read it),
* your photos/documents via MTP or `adb pull /sdcard`,
* the exact APK/firmware version currently installed.

Verify:

```sh
adb shell "ls -l /external_sd/backup-*.img"
adb pull /external_sd/backup-boot.img ./backup-boot.img
```

## 2. Recovery levels

| Failure | Recovery |
| --- | --- |
| pmOS does not boot, TWRP still starts | restore `boot` + `vendor_boot` from backup, or flash Odin tar |
| TWRP does not start | Download Mode + Odin: flash a known-good TWRP or stock firmware |
| Userdata repartitioned, Android gone | flash stock SM-T733 firmware with Odin (wipes everything) |
| Device black, no Download Mode | keep charged; try a USB jig / service center. This port cannot help. |

## 3. Restore the boot chain from TWRP

Boot TWRP and run:

```sh
adb shell "dd if=/external_sd/pmos-backup-YYYYmmdd-HHMMSS/boot.img of=/dev/block/by-name/boot bs=1M"
adb shell "dd if=/external_sd/pmos-backup-YYYYmmdd-HHMMSS/vendor_boot.img of=/dev/block/by-name/vendor_boot bs=1M"
adb shell "dd if=/external_sd/pmos-backup-YYYYmmdd-HHMMSS/dtbo.img of=/dev/block/by-name/dtbo bs=1M"
adb reboot
```

On Android, `/dev/block/by-name/` is the reliable path. If TWRP does not
provide it, use `findfs PARTLABEL=boot` etc.

## 4. Download Mode

1. Power off completely.
2. Hold **Volume Up + Volume Down** while connecting the USB cable.
3. Press **Volume Up** at the warning screen to enter Download Mode.
   (The usual Volume Down + Power combo does not work on SM-T733.)
4. Connect USB. On Linux, `lsusb` should show a Samsung device.
5. Flash with Odin4:

```sh
odin4 -a build/out/odin/samsung-gts7fewifi-odin.tar
```

Do not unplug during the flash. A failed boot-chain flash usually still leaves
Download Mode available.

## 5. Stock firmware

This repository does **not** ship stock firmware. To fully revert:

1. Download the correct SM-T733 (Wi-Fi, region-matched) firmware.
2. Verify its hash from the source.
3. Flash with Odin using the vendor's instructions.
4. Accept that this wipes all data.

Never flash firmware for SM-T736/SM-T735 or a cellular variant. The model must
be `SM-T733`.

## 6. Rescuing a failed TWRP ZIP

If the wrapper restored `boot`/`vendor_boot`, the device should boot
Android/TWRP again. If it does not:

1. Re-enter TWRP.
2. Restore both images manually (section 3).
3. Check that `vendor_boot.img` is not larger than 69,206,016 bytes.
4. Check the TWRP log for a failed `parted` or `dd`.
5. Do not retry the same ZIP until the cause is understood.

## 7. Logs worth keeping

```sh
adb shell dmesg > dmesg.txt
adb shell cat /proc/last_kmsg > last_kmsg.txt  # if present
adb pull /tmp/postmarketos/pmos.log pmos.log
adb shell cat /proc/device-tree/model
```

Attach these to any bug report. Do not paste your own passwords or Wi-Fi keys.
