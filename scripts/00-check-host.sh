#!/bin/sh
# Check whether this host can build the SM-T733 port with pmbootstrap.
# This script is read-only: it never installs packages or changes the system.
set -u

fail=0
warn=0

say()  { printf '%s\n' "$*"; }
ok()   { printf '  [ok]   %s\n' "$*"; }
miss() { printf '  [miss] %s\n' "$*"; fail=$((fail + 1)); }
note() { printf '  [warn] %s\n' "$*"; warn=$((warn + 1)); }

say "== Host =="
say "  arch:     $(uname -m)"
say "  kernel:   $(uname -r)"
say "  distro:   $(. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME" || echo unknown)"
[ "$(uname -m)" = "x86_64" ] || miss "x86_64 host required for the fastest pmbootstrap chroots"

say "== Required tools =="
for t in git curl tar sha512sum python3 make gcc bison flex dtc openssl zstd unzip kpartx losetup ps chroot sh; do
	if command -v "$t" >/dev/null 2>&1; then
		ok "$t"
	else
		miss "$t"
	fi
done
command -v clang >/dev/null 2>&1 && ok "clang ($(clang --version | head -n1))" || miss "clang"
command -v ld.lld >/dev/null 2>&1 && ok "ld.lld" || miss "ld.lld"
command -v bc >/dev/null 2>&1 || note "bc not on host (only needed for host-side kernel builds; the chroot installs it)"

say "== pmbootstrap =="
if command -v pmbootstrap >/dev/null 2>&1; then
	ok "pmbootstrap ($(pmbootstrap --version 2>/dev/null || echo unknown))"
else
	note "pmbootstrap not in PATH; scripts/10-setup-pmbootstrap.sh installs a pinned copy"
fi

say "== root escalation =="
if sudo -n true 2>/dev/null; then
	ok "passwordless sudo"
elif command -v sudo >/dev/null 2>&1; then
	note "sudo exists but needs a password; pmbootstrap will prompt when building"
else
	miss "sudo (pmbootstrap needs root for chroots and loop devices)"
fi

say "== Disk space =="
avail_kb=$(df -Pk . | awk 'NR==2 {print $4}')
avail_gb=$((avail_kb / 1024 / 1024))
say "  ${avail_gb} GiB free in $(pwd)"
[ "$avail_gb" -ge 40 ] && ok ">= 40 GiB free" || miss "at least 40 GiB free (kernel + chroots + images)"
say "  RAM: $(awk '/MemTotal/ {printf "%.1f GiB", $2/1024/1024}' /proc/meminfo)"

say ""
if [ "$fail" -ne 0 ]; then
	say "Result: $fail required item(s) missing. Install them with your distro package manager."
	say "  kpartx: Arch/CachyOS -> sudo pacman -S multipath-tools"
	exit 1
fi
say "Result: host looks usable. $warn warning(s)."
