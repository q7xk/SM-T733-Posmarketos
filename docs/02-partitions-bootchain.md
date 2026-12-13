# Partitions and boot chain

## 1. Why header version 3 changes everything

`SM-T733` uses Android's GKI boot header **version 3**. The image split is:

```
boot.img (header v3)
  ├─ kernel        (Image, with the mainline DTB embedded by pmos_dtb.o)
  ├─ cmdline       (kernel-cmdline.conf)
  ├─ header v3
  └─ no initramfs

vendor_boot.img (header v3)
  ├─ vendor_ramdisk  (pmOS initramfs from mkinitfs/boot-deploy)
  ├─ dtb             (stock Samsung vendor_boot DTB)
  ├─ vendor_cmdline
  └─ header v3
```

Header version 2 devices put the initramfs in `boot.img`. This device does
not. The practical rules are:

* `boot.img` alone boots the stock Android initramfs, not pmOS.
* `vendor_boot.img` alone boots the pmOS initramfs but the wrong kernel.
* Both must come from the same build.

`boot-deploy` implements this split in `create_bootimg()`:

```sh
mkbootimg --header_version 3 \
  --dtb "$_dtb" \
  --kernel "$_kernelfile" \
  --vendor_ramdisk "$_ramdisk" \
  --vendor_cmdline "$(get_cmdline)" \
  --pagesize 4096 \
  --vendor_boot "$_vendor_bootimg" \
  -o "$_bootimg"
```

It then copies both `boot.img` and `vendor_boot.img` to `/boot`, which is why
the recovery ZIP contains both inside `rootfs.tar.gz`.

## 2. What this repository builds

| Artifact | Producer | Contents |
| --- | --- | --- |
| `boot.img` | `boot-deploy` via `mkinitfs` | kernel `Image` + cmdline, header v3 |
| `vendor_boot.img` | `boot-deploy` via `mkinitfs` | pmOS initramfs + `sboot-vendor-boot.dtb` |
| `pmos-<device>.zip` | `pmbootstrap install --android-recovery-zip` | rootfs + stock installer chroot |
| `*-twrp.zip` | `scripts/50-patch-recovery-zip.sh` | the above + guarded wrapper + `vendor_boot.img` |
| `*-odin.tar` | `scripts/40-make-odin-tar.sh` | `boot.img` + `vendor_boot.img` |

The DTB split is deliberate:

* The **mainline DTS** (`sm7325-samsung-gts7fewifi.dts`) is compiled and linked
  into the kernel by `gts7fewifi-builtin-dtb.patch`. The kernel therefore uses
  the mainline description of the hardware.
* The **stock DTB** (`sboot-vendor-boot.dtb`) is installed as
  `/boot/dtbs/qcom/sm7325-samsung-gts7fewifi.dtb` and packed into
  `vendor_boot.img`. The bootloader expects this DTB, and the kernel's
  `pmos_reserve_from_bl()` reads its `/reserved-memory` nodes to avoid
  clobbering firmware regions.

Do not replace `sboot-vendor-boot.dtb` with the freshly built DTB. It is not a
stale copy; it is the handoff blob.

## 3. Partition sizes

Verified from `Bush-cat/android_device_samsung_gts7fewifi-twrp`:

| Partition | Bytes | Human | Notes |
| --- | ---: | ---: | --- |
| `boot` | 100,663,296 | 96 MiB | header v3 kernel |
| `vendor_boot` | 69,206,016 | 66 MiB | header v3 initramfs + DTB |
| `dtbo` | 25,165,824 | 24 MiB | not modified |
| `recovery` | 101,584,896 | ~96.9 MiB | TWRP |
| `super` | 8,325,693,440 | ~7.75 GiB | dynamic Android partitions |
| `userdata` | remainder | — | pmOS rootfs target |

The scripts refuse `vendor_boot.img` larger than 69,206,016 bytes and
`boot.img` larger than 100,663,296 bytes. If a future kernel exceeds those
limits, reduce the initramfs or the kernel size; do not blindly flash.

## 4. Internal-storage layout

The stock postmarketOS recovery installer runs `parted` on `userdata`:

```
userdata (physical)
  ├─ pmOS_boot   ext2/ext4, 256 MiB, label pmOS_boot
  └─ pmOS_root   ext4, rest, label pmOS_root
```

It then extracts `rootfs.tar.gz` into `pmOS_root`, writes `boot.img` to the
physical `boot` partition, and leaves `vendor_boot` untouched. The guarded
wrapper adds the missing `vendor_boot` write.

This layout has no Android userdata left. There is no tested way to keep
Android and pmOS side by side with this installer.

## 5. AVB / vbmeta

Custom boot images are not signed with Samsung's keys. The bootloader must be
unlocked and vbmeta verification disabled. A device that already runs TWRP
normally has this done. If you start from stock:

1. Unlock the bootloader (destroys data).
2. Flash a patched/empty vbmeta while flashing TWRP.
3. Only then flash pmOS.

This repo does **not** automate bootloader unlocking or vbmeta patching.

## 6. Inspecting images

On the host, after a build:

```sh
# Header version, kernel/ramdisk sizes, cmdline
build/venv/bin/pmbootstrap bootimg_analyze build/out/odin/boot.img
build/venv/bin/pmbootstrap bootimg_analyze build/out/odin/vendor_boot.img

# Raw header fields (offset 40 is header_version in boot v3,
# offset 8 in vendor_boot v3)
python3 - <<'PY'
import struct
for p, off, magic in [("boot.img", 40, b"ANDROID!"),
                      ("vendor_boot.img", 8, b"VNDRBOOT")]:
    d = open(p, "rb").read(64)
    print(p, d[:8] == magic, struct.unpack_from("<I", d, off)[0])
PY
```

## 7. Download Mode / Odin

Samsung S-Boot does not implement fastboot. The documented path is:

```sh
odin4 -a build/out/odin/samsung-gts7fewifi-odin.tar
```

The tar contains only `boot.img` and `vendor_boot.img`. It does not contain a
PIT, bootloader, `userdata`, `super`, `persist` or `efs`, so it cannot repair a
broken rootfs by itself. Use it to update the boot chain after the rootfs has
been installed.

Heimdall is not the primary path. The deviceinfo names the partitions, but
heimdall support for SM7325 Download Mode is unproven; `pmbootstrap flasher`
also refuses header v3 with `heimdall-bootimg`.
