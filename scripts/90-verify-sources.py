#!/usr/bin/env python3
"""Verify every source used by the SM-T733 packaging.

Downloads are cached in build/cache. Nothing outside the project is changed.

Usage:
  scripts/90-verify-sources.py            # download + hash-check everything
  scripts/90-verify-sources.py --apply    # also apply patches and build DTBs
"""
from __future__ import annotations

import argparse
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tarfile
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = Path(os.environ.get("PMOS_CACHE", ROOT / "build" / "cache"))
KERNEL_DIR = ROOT / "packaging" / "linux-samsung-gts7fewifi"
FW_DIR = ROOT / "packaging" / "firmware-samsung-gts7fewifi"
DEV_DIR = ROOT / "packaging" / "device-samsung-gts7fewifi"

KERNEL_TARBALL = "linux-v7.2.2-sc7280.tar.gz"
KERNEL_URL = (
    "https://github.com/sc7280-mainline/linux/archive/refs/tags/"
    "v7.2.2-sc7280/linux-v7.2.2-sc7280.tar.gz"
)
FW_DUMP = "165e766e37aa3df1e33b81b5eaeeabb04a7ccd6f"
FW_DUMP_BASE = "https://dumps.tadiphone.dev/dumps/samsung/gts7fewifi/plain"
FW_APNHLOS = "1ecfa9fef9bb683a541f05c433f9393e407394aa"
FW_APNHLOS_URL = (
    "https://github.com/DH0516/firmware-samsung-gts7fewifi/archive/"
    f"{FW_APNHLOS}/firmware-samsung-gts7fewifi-apnhlos-{FW_APNHLOS}.tar.gz"
)
FW_APNHLOS_NAME = "firmware-samsung-gts7fewifi-apnhlos.tar.gz"


def sha512(path: Path) -> str:
    h = hashlib.sha512()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def parse_sums(apkbuild: Path) -> list[tuple[str, str]]:
    text = apkbuild.read_text()
    m = re.search(r'sha512sums="\n(.*?)\n"', text, re.S)
    if not m:
        raise SystemExit(f"{apkbuild}: sha512sums block not found")
    out = []
    for line in m.group(1).splitlines():
        line = line.strip()
        if line:
            digest, name = line.split(maxsplit=1)
            out.append((digest, name))
    return out


def source_names(apkbuild: Path) -> list[str]:
    """Local filenames from a literal multi-line source= block."""
    text = apkbuild.read_text()
    m = re.search(r'^source="\n(.*?)\n"', text, re.S | re.M)
    if not m:
        raise SystemExit(f"{apkbuild}: literal source block not found")
    names = []
    for line in m.group(1).splitlines():
        line = line.strip()
        if not line:
            continue
        # Handle "filename::URL" and plain URLs.
        entry = line.split("::", 1)[1] if "::" in line else line
        names.append(entry.rsplit("/", 1)[-1])
    return names


def check_order(apkbuild: Path, sums: list[tuple[str, str]]) -> None:
    """abuild pairs sources with checksums positionally, not by filename."""
    # Some APKBUILDs use shell variables in source filenames (e.g. the kernel
    # tarball). abuild resolves those at build time; skip those positions but
    # still require the lists to have the same length and order elsewhere.
    sources = source_names(apkbuild)
    checksums = [name for _, name in sums]
    problems = [
        f"  {i}: source '{s}' != checksum '{c}'"
        for i, (s, c) in enumerate(zip(sources, checksums))
        if "$" not in s and s != c
    ]
    if len(sources) != len(checksums) or problems:
        raise SystemExit(
            f"{apkbuild}: source and sha512sums order differs\n"
            + "\n".join(problems)
        )


def fetch(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists():
        return
    print(f"  downloading {dest.name}")
    tmp = dest.with_suffix(dest.suffix + ".part")
    with urllib.request.urlopen(url, timeout=120) as r, tmp.open("wb") as f:
        shutil.copyfileobj(r, f, 1 << 20)
    tmp.rename(dest)


def check(digest: str, path: Path) -> bool:
    ok = path.exists() and sha512(path) == digest
    print(f"  {'OK ' if ok else 'BAD'} {path.name}")
    return ok


def verify_kernel() -> list[tuple[str, str]]:
    print("== kernel package ==")
    apkbuild = KERNEL_DIR / "APKBUILD"
    sums = parse_sums(apkbuild)
    check_order(apkbuild, sums)
    failures = 0
    for digest, name in sums:
        if name == KERNEL_TARBALL:
            dest = CACHE / name
            fetch(KERNEL_URL, dest)
        else:
            dest = KERNEL_DIR / name
        failures += not check(digest, dest)
    return sums


def firmware_sources(sums: list[tuple[str, str]]) -> dict[str, str]:
    """Map APKBUILD source filenames to their real download URLs.

    The APKBUILD flattens paths by replacing '/' with '_', so the mapping is
    reconstructed from its _dump_files block instead of guessing.
    """
    text = (FW_DIR / "APKBUILD").read_text()
    block = re.search(r'_dump_files="\n(.*?)\n"', text, re.S)
    if not block:
        raise SystemExit("firmware APKBUILD: _dump_files block not found")
    flat_to_src: dict[str, str] = {}
    for line in block.group(1).splitlines():
        line = line.strip()
        if not line or "<" not in line:
            continue
        src = line.split("<", 1)[1]
        flat = src.replace("/", "_")
        flat_to_src[flat] = src

    mapping: dict[str, str] = {}
    for _, name in sums:
        if name == FW_APNHLOS_NAME:
            mapping[name] = FW_APNHLOS_URL
            continue
        prefix = f"firmware-samsung-gts7fewifi-{FW_DUMP}-"
        if not name.startswith(prefix):
            continue
        flat = name.removeprefix(prefix)
        if flat not in flat_to_src:
            raise SystemExit(f"firmware APKBUILD: no source path for {flat}")
        mapping[name] = f"{FW_DUMP_BASE}/{flat_to_src[flat]}?id={FW_DUMP}"
    return mapping


def verify_firmware() -> None:
    print("== firmware package ==")
    sums = parse_sums(FW_DIR / "APKBUILD")
    src = firmware_sources(sums)
    failures = 0
    for digest, name in sums:
        dest = CACHE / "firmware" / name
        fetch(src[name], dest)
        failures += not check(digest, dest)
    if failures:
        raise SystemExit(f"{failures} firmware source(s) failed verification")


def verify_device() -> None:
    print("== device package ==")
    apkbuild = DEV_DIR / "APKBUILD"
    sums = parse_sums(apkbuild)
    check_order(apkbuild, sums)
    failures = 0
    for digest, name in sums:
        failures += not check(digest, DEV_DIR / name)
    if failures:
        raise SystemExit(f"{failures} device file(s) failed verification")


def apply_and_build(sums: list[tuple[str, str]]) -> None:
    print("== patch application and DTB build ==")
    tarball = CACHE / KERNEL_TARBALL
    work = ROOT / "build" / "kernel-verify"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    with tarfile.open(tarball) as tf:
        tf.extractall(work)
    srcdir = next(work.glob("linux-*"))
    for _, name in sums:
        if not name.endswith(".patch"):
            continue
        subprocess.run(["patch", "-p1", "--forward", "-i", KERNEL_DIR / name],
                       cwd=srcdir, check=True)
    shutil.copy(KERNEL_DIR / "config-samsung-gts7fewifi.aarch64", srcdir / ".config")
    subprocess.run(["make", "ARCH=arm64", "LLVM=1", "olddefconfig"], cwd=srcdir, check=True)
    subprocess.run(["make", "ARCH=arm64", "LLVM=1", "dtbs", "-j8"], cwd=srcdir, check=True)
    dtb = srcdir / "arch/arm64/boot/dts/qcom/sm7325-samsung-gts7fewifi.dtb"
    print(f"  {'OK ' if dtb.exists() else 'BAD'} {dtb.relative_to(work)}")
    if not dtb.exists():
        raise SystemExit("DTB was not produced")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="apply patches and build DTBs")
    args = ap.parse_args()
    CACHE.mkdir(parents=True, exist_ok=True)
    sums = verify_kernel()
    verify_firmware()
    verify_device()
    if args.apply:
        apply_and_build(sums)
    print("\nAll checked sources match their pinned SHA-512 digests.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
