#!/bin/sh
# Create an Odin4-compatible tar from a built pmOS recovery ZIP.
#
# The ZIP contains rootfs.tar.gz, which contains the boot-deploy output:
#   ./boot/boot.img        (GKI header v3, kernel only)
#   ./boot/vendor_boot.img (GKI header v3, initramfs + Samsung stock DTB)
#
# Odin/Download Mode is the primary flash path for this device. The tar only
# contains images; it never contains a PIT, bootloader, or userdata image.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/scripts/common.sh"

ZIP=${1:-"$ROOT/build/out/pmos-$DEVICE.zip"}
OUT="$ROOT/build/out/odin"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

[ -f "$ZIP" ] || { echo "ZIP not found: $ZIP" >&2; exit 1; }
mkdir -p "$OUT"

echo "Extracting rootfs.tar.gz from $ZIP"
unzip -p "$ZIP" rootfs.tar.gz > "$TMP/rootfs.tar.gz"

for entry in boot.img vendor_boot.img; do
	path=$(tar -tzf "$TMP/rootfs.tar.gz" | grep -E "(^|/)boot/$entry$" | head -n1 || true)
	[ -n "$path" ] || { echo "boot/$entry missing from rootfs.tar.gz" >&2; exit 1; }
	tar -xzf "$TMP/rootfs.tar.gz" -C "$TMP" "$path"
	cp -f "$TMP/$path" "$OUT/$entry"
done

python3 - "$OUT/boot.img" "$OUT/vendor_boot.img" "$BOOT_MAX" "$VENDOR_BOOT_MAX" <<'PY'
import os, struct, sys

def u32(data, off):
    return struct.unpack_from("<I", data, off)[0]

boot, vendor, boot_max, vendor_max = sys.argv[1:5]
boot_max, vendor_max = int(boot_max), int(vendor_max)
errors = []

with open(boot, "rb") as f:
    data = f.read(64)
if data[:8] != b"ANDROID!":
    errors.append(f"{boot}: bad ANDROID! magic")
elif u32(data, 40) != 3:
    errors.append(f"{boot}: header_version={u32(data, 40)}, expected 3")
if os.path.getsize(boot) > boot_max:
    errors.append(f"{boot}: {os.path.getsize(boot)} bytes > boot partition {boot_max}")

with open(vendor, "rb") as f:
    vdata = f.read(64)
if vdata[:8] != b"VNDRBOOT":
    errors.append(f"{vendor}: bad VNDRBOOT magic")
elif u32(vdata, 8) != 3:
    errors.append(f"{vendor}: header_version={u32(vdata, 8)}, expected 3")
if os.path.getsize(vendor) > vendor_max:
    errors.append(f"{vendor}: {os.path.getsize(vendor)} bytes > vendor_boot partition {vendor_max}")

for e in errors:
    print("ERROR:", e, file=sys.stderr)
sys.exit(1 if errors else 0)
PY

rm -f "$OUT/$DEVICE-odin.tar"
tar -C "$OUT" -cf "$OUT/$DEVICE-odin.tar" boot.img vendor_boot.img

echo
echo "Created: $OUT/$DEVICE-odin.tar"
ls -lh "$OUT/boot.img" "$OUT/vendor_boot.img" "$OUT/$DEVICE-odin.tar"
cat <<EOF

Flash in Download Mode with Odin4 (Linux):
  odin4 -a "$OUT/$DEVICE-odin.tar"

This flashes boot + vendor_boot only. It does NOT create the pmOS rootfs.
Install the rootfs first (TWRP ZIP or a userdata image), or the device will
boot into the initramfs and wait for a rootfs.
EOF
