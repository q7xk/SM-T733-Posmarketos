# Recovering an SM-T733 with Download Mode only

Verified on hardware on 2026-12-13: the tablet was stuck in the iode OS boot
animation, ADB reported `unauthorized`, and the normal boot/recovery key
combos did nothing. It could still enter Samsung Download Mode.

## 1. Confirm Download Mode

Power off completely, hold **Volume Up + Volume Down**, then connect USB.
At the warning screen press **Volume Up briefly** (a long press triggers OEM
unlock and wipes data).

```sh
lsusb | grep -iE '04e8|05c6'
# 04e8:685d Samsung ... (Download mode)  <- expected
```

## 2. Tools and image (verified links)

| File | Source | SHA-256 |
| --- | --- | --- |
| `odin4` 5.0.4 x86_64 | `https://github.com/Llucs/odin4/releases/download/5.0.4/odin4_x86_64_5.0.4-40a0096` | `a35199f8a3f1b07c79eaf1f0f675e94f45a5edc9e75c79a1e45b01d423ac9644` |
| TWRP 3.7.1 tar | `https://github.com/Bush-cat/android_device_samsung_gts7fewifi-twrp/releases/download/twrp-3.7.1_12-2/twrp-3.7.1_12-2-gts7fewifi.tar` | `c003f58ec78d76228721f71589027f11e84ad4bc7a3bf89cded0c765073f6cb1` |

The tar contains a single `recovery.img` of exactly 101,584,896 bytes, which
matches the SM-T733 recovery partition.

```sh
mkdir -p /tmp/opencode/gts7fewifi-twrp
cd /tmp/opencode/gts7fewifi-twrp
curl -fsSL -o odin4 "https://github.com/Llucs/odin4/releases/download/5.0.4/odin4_x86_64_5.0.4-40a0096"
curl -fsSL -o twrp.tar "https://github.com/Bush-cat/android_device_samsung_gts7fewifi-twrp/releases/download/twrp-3.7.1_12-2/twrp-3.7.1_12-2-gts7fewifi.tar"
chmod +x odin4
sha256sum odin4 twrp.tar
./odin4 -l        # must list the device, e.g. /dev/bus/usb/001/009
```

If `odin4 -l` reports `LIBUSB_ERROR_ACCESS`, install the udev rule from the
odin4 repository and replug the device:

```sh
sudo cp /path/to/odin4/udev/60-odin4.rules /etc/udev/rules.d/60-odin4.rules
sudo udevadm control --reload-rules
sudo udevadm trigger
```

## 3. Dry-run, then flash TWRP

```sh
./odin4 --check-only -a twrp.tar
```

If validation passes:

```sh
./odin4 -a twrp.tar
```

Wait for `PASS`. Do **not** use `--reboot`: boot into recovery immediately
so the stock system cannot replace it.

## 4. Boot TWRP right away

1. Hold **Volume Down + Power** for 8–10 s until the screen goes black.
2. Release immediately.
3. Hold **Volume Up + Power** with the USB cable connected until TWRP shows.
4. In TWRP, `adb devices` should show `recovery` / `sideload` instead of
   `unauthorized`.

Do not sideload the pmOS ZIP until you have accepted that it repartitions
`userdata` and destroys Android/iode data. See
[docs/04-install-internal-storage.md](04-install-internal-storage.md).
