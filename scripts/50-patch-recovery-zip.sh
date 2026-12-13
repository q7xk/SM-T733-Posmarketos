#!/bin/sh
# Turn a stock pmbootstrap recovery ZIP into a guarded SM-T733 ZIP:
#   - adds model checks and a destructive-install confirmation,
#   - adds boot/vendor_boot/dtbo backups,
#   - adds vendor_boot.img and flashes it (GKI header v3),
#   - restores boot images if the stock installer fails.
#
# It does not rebuild the rootfs or the installer chroot; it only wraps the
# stock update-binary, so the result tracks pmbootstrap's own ZIP contents.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/scripts/common.sh"

IN=${1:-"$ROOT/build/out/pmos-$DEVICE.zip"}
OUT=${2:-"$ROOT/build/out/pmos-$DEVICE-twrp.zip"}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

[ -f "$IN" ] || { echo "Input ZIP not found: $IN" >&2; exit 1; }

echo "Unpacking $IN"
unzip -q "$IN" -d "$TMP"

ORIG="$TMP/META-INF/com/google/android/update-binary"
[ -f "$ORIG" ] || { echo "Not a recovery ZIP: missing $ORIG" >&2; exit 1; }
mv -f "$ORIG" "$TMP/update-binary.orig"
cp -f "$ROOT/installer/twrp/update-binary" "$ORIG"
chmod 755 "$ORIG" "$TMP/update-binary.orig"

echo "Extracting vendor_boot.img from rootfs.tar.gz"
tar -xzf "$TMP/rootfs.tar.gz" -C "$TMP" --wildcards '*boot/vendor_boot.img' \
	|| { echo "vendor_boot.img missing; was the kernel built with header v3?" >&2; exit 1; }
VB=$(find "$TMP" -type f -path '*/boot/vendor_boot.img' | head -n1)
[ -n "$VB" ] || { echo "vendor_boot.img not found after extraction." >&2; exit 1; }
cp -f "$VB" "$TMP/vendor_boot.img"
rm -rf "$TMP/boot"

python3 - "$TMP/vendor_boot.img" "$VENDOR_BOOT_MAX" <<'PY'
import os, struct, sys
path, limit = sys.argv[1], int(sys.argv[2])
data = open(path, "rb").read(16)
if data[:8] != b"VNDRBOOT":
    sys.exit(f"{path}: bad VNDRBOOT magic")
if struct.unpack_from("<I", data, 8)[0] != 3:
    sys.exit(f"{path}: header_version != 3")
if os.path.getsize(path) > limit:
    sys.exit(f"{path}: image larger than partition ({limit} bytes)")
PY

echo "Packing $OUT"
rm -f "$OUT"
python3 - "$TMP" "$OUT" <<'PY'
import os, sys, zipfile
src, out = sys.argv[1:3]
# zipfile.write() streams the file instead of loading rootfs.tar.gz into RAM.
with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_STORED,
                     allowZip64=True) as z:
    for root, _dirs, files in os.walk(src):
        for name in files:
            path = os.path.join(root, name)
            z.write(path, os.path.relpath(path, src))
PY

cat <<EOF

Created: $OUT
Contents added:
  vendor_boot.img             (GKI v3, flashed by the wrapper)
  update-binary.orig          (stock pmbootstrap installer)
  META-INF/.../update-binary  (guarded wrapper)

Before sideloading, read docs/05-twrp-sideload.md and create the
confirmation file on the device:
  echo SM-T733 > /tmp/confirm.txt
  adb push /tmp/confirm.txt /sdcard/pmos-install.confirm

Then:
  adb sideload "$OUT"
EOF
