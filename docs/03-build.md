# Building

## 1. Requirements

* x86_64 Linux host, 8 GB RAM recommended (the kernel build peaks above 4 GB),
  40 GiB free disk.
* `git`, `curl`, `python3` (>= 3.10), `make`, `gcc`, `bc`, `bison`, `flex`,
  `dtc`, `openssl`, `zstd`, `unzip`, `zip`, `clang`, `lld`.
* pmbootstrap ayrıca `kpartx`, `losetup`, `ps`, `tar`, `chroot` ve `sh` ister.
  Arch/CachyOS'ta `kpartx` için: `sudo pacman -S multipath-tools`.
* `sudo` for pmbootstrap's chroots and loop mounts.
* An aarch64 cross toolchain is **not** required on the host; pmbootstrap uses
  its own native chroot and LLVM (the kernel package uses `LLVM=1`).

Run the read-only host check first:

```sh
scripts/00-check-host.sh
```

## 2. Pinned tooling

Header v3 support is critical here. The pinned pmaports commit ships
`main/boot-deploy` 0.25.0 (verified: it calls `mkbootimg --header_version 3
--vendor_ramdisk ... --vendor_boot vendor_boot.img`), and
`postmarketos-mkinitfs` 2.12.2 depends on `boot-deploy>=0.23.0`. The old
`boot-deploy` 0.18 only knew header v2 and would silently produce a boot.img
without an initramfs. The device package therefore depends on
`android-tools-mkbootimg` (the real `mkbootimg` binary), not on the
`mkbootimg-osm0sis` virtual, whose binary is named `mkbootimg-osm0sis` and is
only used for the legacy `dt.img` path.

`scripts/common.sh` pins:

| Tool | Commit | Date |
| --- | --- | --- |
| pmbootstrap | `50ced16d4766c4c5c4f7bfdd48076ad36d67bbfd` | 2026-12-02 |
| pmaports | `e29cf33e0cd035da201c836a8426b9b8369f075b` | 2026-12-12 |

Install them inside the project:

```sh
scripts/10-setup-pmbootstrap.sh   # build/venv + build/pmbootstrap
scripts/20-prepare-pmaports.sh    # build/pmaports + three local packages
```

`20-prepare-pmaports.sh` copies `packaging/*` into
`build/pmaports/device/testing/`. `packaging/` remains the source of truth; the
checkout is disposable.

## 3. Verify sources before building

```sh
scripts/90-verify-sources.py          # hashes only
scripts/90-verify-sources.py --apply  # + patch application and DTB build
```

This downloads the 254 MiB kernel tarball, the firmware dump files and the
ADSP/WPSS archive into `build/cache/`, checks every SHA-512, optionally
applies all 18 patches and builds
`arch/arm64/boot/dts/qcom/sm7325-samsung-gts7fewifi.dtb`.

## 4. Build the rootfs and recovery ZIP

```sh
scripts/30-build.sh
```

This runs, in order:

```sh
pmbootstrap --aports=build/pmaports config device samsung-gts7fewifi
pmbootstrap --aports=build/pmaports config ui plasma-mobile
pmbootstrap --aports=build/pmaports config kernel samsung-gts7fewifi
pmbootstrap --aports=build/pmaports config user pmos
pmbootstrap --aports=build/pmaports -y install \
  --android-recovery-zip \
  --recovery-install-partition userdata \
  --password <temporary>
```

`--recovery-install-partition userdata` is mandatory: the default (`system`)
would target the dynamic `super` partition, which this installer cannot use.

Output: `build/out/pmos-samsung-gts7fewifi.zip`.

The first build compiles the kernel, modules and initramfs. Expect 30–90
minutes depending on the host. pmbootstrap will ask for sudo.

### Why Plasma Mobile

`postmarketos-ui-plasma-mobile` requires hardware acceleration; the Adreno 642L
is supported by the mainline MSM/KGSL driver in this kernel. Phosh is
available as a secondary choice:

```sh
build/venv/bin/pmbootstrap --aports=build/pmaports config ui phosh
```

The device package ships `/usr/share/phosh/phoc.ini` with `scale = 2` for the
2560×1600 panel. It also installs `powerdevilrc` (disables DPMS blank, dimming
and auto-suspend), a udev rule that hides the duplicate `qpnp_pon` input from
libinput, and the `gts7fewifi-pon` daemon with OpenRC/systemd units. Plasma Mobile scaling is set on first boot in
**Settings → Display and Brightness** (or `System Settings → Display`); do not
force a global `QT_SCALE_FACTOR`, because it double-scales the shell.

### Filesystem

The default (`ext4`) is used. The stock installer formats `pmOS_root` as ext4
and `pmOS_boot` as ext2, falling back to ext4.

## 5. Build the flashable artifacts

```sh
scripts/40-make-odin-tar.sh      # Odin tar: boot + vendor_boot
scripts/50-patch-recovery-zip.sh # guarded TWRP sideload ZIP
```

They extract the images from the ZIP's `rootfs.tar.gz`; no second kernel
build is needed.

## 6. Integrating into a real pmaports clone

To submit upstream, copy the three directories from `packaging/` into
`device/testing/` of a pmaports checkout and run:

```sh
pmbootstrap lint
pmbootstrap build device-samsung-gts7fewifi
pmbootstrap build linux-samsung-gts7fewifi
pmbootstrap build firmware-samsung-gts7fewifi
```

Keep the `# Based on … DH0516` attribution. The device and kernel packages are
new, so they belong in `device/testing/` until hardware validation is done.

## 7. Troubleshooting

| Symptom | Cause / fix |
| --- | --- |
| `bc: command not found` during kernel build | The original APKBUILD missed `bc`. This repo adds it to `makedepends`; install `bc` on the host too if you build the kernel outside pmbootstrap. |
| `olddefconfig` asks questions | The config is for 7.2.2; use the pinned tarball exactly. |
| `vendor_boot.img` missing | Kernel was not built with header v3, or `boot-deploy` is too old. The pinned pmaports ships `boot-deploy` 0.25.0 and `postmarketos-mkinitfs` requires ≥ 0.23; header v3 is generated by the `mkbootimg` binary from `android-tools-mkbootimg`, which the device package depends on. |
| `pmbootstrap flasher` rejects header v3 | Expected with `heimdall-bootimg`. Use `scripts/40-make-odin-tar.sh` / the TWRP ZIP. |
| Build fails in `pmbootstrap` with loop/mount errors | Run from a normal user with working `sudo`; do not run pmbootstrap itself as root. |
| `zip` not found | Install `zip`; it is only needed for the TWRP wrapper. |

## 8. What has been verified

* All sources and their SHA-512 digests.
* All 18 patches apply to the `v7.2.2-sc7280` tarball with `patch -p1`.
* `make ARCH=arm64 LLVM=1 olddefconfig dtbs` produces the device DTB.
* Full `make ARCH=arm64 LLVM=1` build status is recorded in
  [docs/09-verification-log.md](09-verification-log.md).

A full pmbootstrap build (chroots, package installation, initramfs,
`boot-deploy`) has **not** been run on this host; it requires sudo, which was
not available in the research environment.
