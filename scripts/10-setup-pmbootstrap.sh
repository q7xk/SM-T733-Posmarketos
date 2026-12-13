#!/bin/sh
# Install a pinned pmbootstrap into build/venv. No system packages are changed.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/scripts/common.sh"

mkdir -p "$ROOT/build"
if [ ! -d "$ROOT/build/pmbootstrap/.git" ]; then
	git clone --filter=blob:none "$PMBOOTSTRAP_REPO" "$ROOT/build/pmbootstrap"
fi
git -C "$ROOT/build/pmbootstrap" checkout --force "$PMBOOTSTRAP_COMMIT"

if [ ! -x "$ROOT/build/venv/bin/python" ]; then
	python3 -m venv "$ROOT/build/venv"
fi
"$ROOT/build/venv/bin/python" -m pip install --upgrade pip
"$ROOT/build/venv/bin/python" -m pip install -e "$ROOT/build/pmbootstrap"

"$ROOT/build/venv/bin/pmbootstrap" --version
cat <<EOF

pmbootstrap is installed in:
  $ROOT/build/venv

Use it with:
  $ROOT/build/venv/bin/pmbootstrap --aports="$ROOT/build/pmaports" <command>

Run scripts/20-prepare-pmaports.sh first to create build/pmaports.
EOF
