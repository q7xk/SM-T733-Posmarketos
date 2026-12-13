# Third-party notices

This repository packages and modifies work from several projects. Keep these
attributions when redistributing.

## postmarketOS / pmaports

* pmbootstrap, pmaports, mkinitfs, boot-deploy: GPL-2.0-or-later / GPL-3.0-or-later.
* Recovery installer: GPL-3.0-or-later, originally by Attila Szollosi.
* `pmaports` deviceinfo/APKBUILD conventions.

## SM-T733 port

* Device, kernel and firmware packaging: Daniel Ha (`DH0516`),
  <https://gitlab.nura.eco/DH0516/pmaports> branch
  `add-samsung-gts7fewifi-mainline`.
* Mainline kernel tree: <https://github.com/sc7280-mainline/linux>,
  tag `v7.2.2-sc7280`.
* Community wiki notes:
  <https://wiki.nura.eco/wiki/Samsung_Galaxy_Tab_S7_FE_Wi-Fi_(samsung-gts7fewifi)>.

## Downstream reference

* Kernel: <https://github.com/Bush-cat/android_kernel_samsung_sm7325>,
  branch `lineage-22.1-gts7fewifi`.
* TWRP device tree:
  <https://github.com/Bush-cat/android_device_samsung_gts7fewifi-twrp>.
* LineageOS device/common trees: `Sujant-h/android_device_samsung_gts7fewifi`,
  `Sujant-h/android_device_samsung_sm7325-common`.

## Firmware

* Stock dump: <https://dumps.tadiphone.dev/dumps/samsung/gts7fewifi>,
  commit `165e766e37aa3df1e33b81b5eaeeabb04a7ccd6f`.
* ADSP/WPSS archive: <https://github.com/DH0516/firmware-samsung-gts7fewifi>,
  commit `1ecfa9fef9bb683a541f05c433f9393e407394aa`.
* Firmware is proprietary. It is included as a build input for
  interoperability, not relicensed.

## Kernel patches

The patches in `packaging/linux-samsung-gts7fewifi/` are GPL-2.0-only and are
derived from the upstream Linux kernel and the SM7325 mainline work. Each
patch retains its original authorship in its commit message/headers where
present.
