#!/bin/sh
# Create build/pmaports at a pinned commit and install the three local packages
# into device/testing/. The checkout is disposable; packaging/ is the source of
# truth.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/scripts/common.sh"

PMAPORTS="$ROOT/build/pmaports"
mkdir -p "$ROOT/build"

if [ ! -d "$PMAPORTS/.git" ]; then
	git clone --filter=blob:none "$PMAPORTS_REPO" "$PMAPORTS"
fi
git -C "$PMAPORTS" checkout --force "$PMAPORTS_COMMIT"

for pkg in device-samsung-gts7fewifi linux-samsung-gts7fewifi firmware-samsung-gts7fewifi; do
	dest="$PMAPORTS/device/testing/$pkg"
	rm -rf "$dest"
	mkdir -p "$dest"
	cp -a "$ROOT/packaging/$pkg/." "$dest/"
	rm -rf "$dest/__pycache__"
done

# Package file hashes are checked separately by scripts/90-verify-sources.sh.

echo "pmaports ready: $PMAPORTS"
echo "packages: device/testing/device-$DEVICE, linux-$KERNEL_FLAVOR, firmware-$DEVICE"
