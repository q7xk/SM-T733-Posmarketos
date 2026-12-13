#!/bin/sh
# Put an already-verified kernel tarball into pmbootstrap's distfile cache.
# Use this when GitHub answers "429 Too Many Requests" during the build.
#
# Usage:
#   scripts/25-seed-distfiles.sh [path/to/linux-v7.2.2-sc7280.tar.gz]
#
# The default path is $PMOS_CACHE/linux-v7.2.2-sc7280.tar.gz, falling back to
# /tmp/verify/cache/linux-v7.2.2-sc7280.tar.gz. The hash is checked against
# the kernel APKBUILD before anything is copied. sudo is required because
# pmbootstrap owns the cache directory as uid 12345.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/scripts/common.sh"

NAME="linux-v7.2.2-sc7280.tar.gz"
SRC=${1:-"${PMOS_CACHE:-/tmp/verify/cache}/$NAME"}
WORK="$ROOT/build/work"

[ -f "$SRC" ] || { echo "Tarball not found: $SRC" >&2; exit 1; }
[ -d "$WORK" ] || { echo "Run scripts/30-build.sh once first." >&2; exit 1; }

expected=$(awk -v n="$NAME" '$2 == n { print $1 }' \
	"$ROOT/packaging/linux-$KERNEL_FLAVOR/APKBUILD")
actual=$(sha512sum "$SRC" | cut -d' ' -f1)
[ "$actual" = "$expected" ] || {
	echo "Hash mismatch: $SRC" >&2
	echo "  expected: $expected" >&2
	echo "  actual:   $actual" >&2
	exit 1
}

for dest in "$WORK/cache_distfiles/$NAME" \
	"$WORK/chroot_native/var/cache/distfiles/$NAME"; do
	[ -d "$(dirname "$dest")" ] || continue
	if [ ! -f "$dest" ]; then
		echo "Copying verified tarball to $dest"
		sudo install -o 12345 -g 12345 -m 644 "$SRC" "$dest"
	else
		echo "Already present: $dest"
	fi
done

echo "Done. Re-run scripts/30-build.sh."
