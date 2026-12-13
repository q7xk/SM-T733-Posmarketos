#!/bin/sh
# Build the postmarketOS rootfs and a recovery-flashable ZIP for SM-T733.
#
# This script is non-destructive: it only creates files under build/.
# Flashing is a separate, explicitly confirmed step (see docs/04- and 05-).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/scripts/common.sh"

PMB="$ROOT/build/venv/bin/pmbootstrap"
APORTS="$ROOT/build/pmaports"
OUT="$ROOT/build/out"

[ -x "$PMB" ] || { echo "Run scripts/10-setup-pmbootstrap.sh first." >&2; exit 1; }
[ -f "$APORTS/device/testing/device-$DEVICE/deviceinfo" ] || {
	echo "Run scripts/20-prepare-pmaports.sh first." >&2; exit 1; }

mkdir -p "$OUT"

# Pin the non-interactive choices. Run 'pmbootstrap init' once instead if you
# want to review/change the base image, timezone, locale, or SSH keys.
"$PMB" --aports="$APORTS" config device "$DEVICE"
"$PMB" --aports="$APORTS" config ui plasma-mobile
"$PMB" --aports="$APORTS" config kernel "$KERNEL_FLAVOR"
"$PMB" --aports="$APORTS" config user pmos

if [ -n "${PMOS_PASSWORD:-}" ]; then
	PASSWORD="$PMOS_PASSWORD"
else
	printf 'Temporary pmOS login password (not stored): '
	stty -echo 2>/dev/null || true
	read -r PASSWORD
	stty echo 2>/dev/null || true
	printf '\n'
fi
[ -n "$PASSWORD" ] || { echo "Empty password is not allowed." >&2; exit 1; }

# 'userdata' is the only partition large enough for a pmOS rootfs on this
# device. The stock installer repartitions it as msdos (pmOS_boot + pmOS_root),
# destroying Android userdata. That is why the TWRP wrapper requires explicit
# confirmation before this ZIP is allowed to run.
"$PMB" --aports="$APORTS" -y install \
	--android-recovery-zip \
	--recovery-install-partition userdata \
	--password "$PASSWORD"

WORK=$("$PMB" --aports="$APORTS" config work)
# build-recovery-zip writes the ZIP into the buildroot chroot:
#   $WORK/chroot_buildroot_<arch>/var/lib/postmarketos-android-recovery-installer/
ZIP=$(find "$WORK" -name "pmos-$DEVICE.zip" -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -n1 | cut -d' ' -f2-)
[ -n "$ZIP" ] || { echo "pmos-$DEVICE.zip not found after install." >&2; exit 1; }
cp -f "$ZIP" "$OUT/pmos-$DEVICE.zip"

echo
echo "Built: $OUT/pmos-$DEVICE.zip"
echo "Next:"
echo "  scripts/40-make-odin-tar.sh       # Download Mode / Odin4 tar"
echo "  scripts/50-patch-recovery-zip.sh  # add model checks + vendor_boot"
