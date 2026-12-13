# TWRP sideload ZIP

## 1. What is different from the stock postmarketOS ZIP

The stock `pmbootstrap install --android-recovery-zip` output:

* repartitions `userdata` into `pmOS_boot` + `pmOS_root`,
* extracts the rootfs,
* flashes **only** `boot.img`.

For GKI header v3 that is not enough: the pmOS initramfs lives in
`vendor_boot.img`. The device would keep the stock vendor_boot and fail to
boot.

`scripts/50-patch-recovery-zip.sh` wraps the stock ZIP without rebuilding it:

```
pmos-samsung-gts7fewifi-twrp.zip
├── META-INF/com/google/android/update-binary   # guarded wrapper
├── update-binary.orig                          # stock installer
├── vendor_boot.img                             # extracted from rootfs.tar.gz
├── rootfs.tar.gz                               # unchanged
├── chroot/                                     # unchanged
└── ...
```

The wrapper performs, in order:

1. **Model check** — `getprop ro.product.device` or
   `/proc/device-tree/model` must contain `gts7fewifi` / `GTS7FEWIFI`.
2. **Confirmation check** — `/external_sd`, `/sdcard` or `/data/media/0` must
   contain `pmos-install.confirm` with exactly `SM-T733` on one line.
3. **Free-space check** — at least 300 MiB free on the backup target.
4. **Backup** — `dd` of `boot`, `vendor_boot` and `dtbo` to
   `<target>/pmos-backup-YYYYmmdd-HHMMSS/`. The target must be *external*
   storage (microSD or USB OTG); `/sdcard` is rejected because it is inside
   `userdata` and would be erased.
5. **vendor_boot validation** — extracts and checks the `VNDRBOOT` magic and
   the 69,206,016-byte limit *before* writing anything.
6. **Stock installer** — runs `update-binary.orig` in a child shell.
7. **vendor_boot flash** — only after the stock installer succeeds, `dd`s
   `vendor_boot.img` and syncs.
8. **Rollback** — any failure after the backups causes `boot` and
   `vendor_boot` to be restored from the backup.

It cannot roll back a repartitioned `userdata`.

## 2. Build and inspect

```sh
scripts/50-patch-recovery-zip.sh
unzip -l build/out/pmos-samsung-gts7fewifi-twrp.zip | grep -E 'vendor_boot|update-binary'
sh -n installer/twrp/update-binary    # syntax check on the host
```

Verify the header version on the host:

```sh
python3 - <<'PY'
import struct
d = open("build/out/odin/vendor_boot.img", "rb").read(16)
print(d[:8], struct.unpack_from("<I", d, 8)[0])
PY
```

Expected: `b'VNDRBOOT' 3`.

## 3. Prepare the device

```sh
# TWRP main UI, ADB enabled
printf 'SM-T733\n' > /tmp/pmos-install.confirm
adb push /tmp/pmos-install.confirm /sdcard/pmos-install.confirm
```

Then **Advanced → ADB Sideload**, swipe, and:

```sh
adb sideload build/out/pmos-samsung-gts7fewifi-twrp.zip
```

## 4. Limitations

* **Untested on hardware.** The wrapper has only been syntax-checked and its
  image checks exercised on the host.
* **Userdata loss.** The stock installer's `parted` step is unchanged.
* **TWRP must be able to write `vendor_boot`.** Most TWRP builds can `dd` to
  any exposed block device, but this is not guaranteed by TWRP's UI. The
  wrapper uses `/dev/block/by-name/vendor_boot` and falls back to
  `findfs PARTLABEL=vendor_boot`.
* **External storage required by default.** If TWRP cannot mount a microSD
  card or USB OTG, the wrapper aborts. If `/sdcard` and the boot chain have
  already been copied to a PC, place a file `/sdcard/pmos-allow-internal-backup`
  containing exactly `PC-BACKUP-VERIFIED` to permit an internal last-resort
  backup. The real backup remains the one on the PC.
* **AVB.** A patched/disabled vbmeta is assumed (normal for a TWRP device).
* **No signature.** The ZIP is not signed; TWRP must have signature
  verification disabled.
* **Rollback scope.** Only `boot` and `vendor_boot` are restored. `dtbo` is
  backed up but never modified.
* **Space.** The backup is ~190 MiB (boot 96 MiB + vendor_boot 66 MiB + dtbo
  24 MiB).

## 5. Manual equivalent (if the wrapper fails)

From TWRP's terminal or `adb shell`, with the ZIP unpacked:

```sh
dd if=/dev/block/by-name/boot        of=/external_sd/boot.img        bs=1M
dd if=/dev/block/by-name/vendor_boot of=/external_sd/vendor_boot.img bs=1M
dd if=/dev/block/by-name/dtbo        of=/external_sd/dtbo.img        bs=1M

# Only after the stock installer has created pmOS_root:
dd if=/path/to/vendor_boot.img of=/dev/block/by-name/vendor_boot bs=1M
```

Do not run the stock installer manually unless you accept the userdata loss.

## 6. Why this is not a universal solution

A TWRP ZIP cannot make the install non-destructive, cannot unlock the
bootloader, and cannot repair a wrong vbmeta. It is a convenience wrapper
around a fundamentally destructive partition layout. Treat it as a tested
automation target, not as a safety net.
