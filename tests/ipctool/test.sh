#!/bin/sh
set -eu
repo=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
tool="$repo/buildroot/board/ipctool.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
mkdir -p "$tmp/proc" "$tmp/usr/lib" "$tmp/sys/bus/usb/devices" "$tmp/sys/devices/usb1/1-1/1-1:1.0" "$tmp/sys/devices/usb1/1-1/1-1:1.1"
cat > "$tmp/proc/cpuinfo" <<'EOF'
processor : 0
vendor_id : GenuineIntel
model name : Test CPU
cpu MHz : 1234.5
flags : fpu hypervisor

processor : 1
EOF
printf 'MemTotal: 12345 kB\n' > "$tmp/proc/meminfo"
printf 'OPENIPC_VERSION=1.2\nBUILD_ID=test-build\nBUILD_SHA=abc\nBUILD_PLATFORM=x86_64\n' > "$tmp/usr/lib/os-release"
printf '1234\n' > "$tmp/sys/devices/usb1/1-1/idVendor"
printf 'abcd\n' > "$tmp/sys/devices/usb1/1-1/idProduct"
printf 'Camera\n' > "$tmp/sys/devices/usb1/1-1/product"
printf '0e\n' > "$tmp/sys/devices/usb1/1-1/1-1:1.0/bInterfaceClass"
printf '01\n' > "$tmp/sys/devices/usb1/1-1/1-1:1.0/bInterfaceSubClass"
printf '0e\n' > "$tmp/sys/devices/usb1/1-1/1-1:1.1/bInterfaceClass"
printf '02\n' > "$tmp/sys/devices/usb1/1-1/1-1:1.1/bInterfaceSubClass"
ln -s ../../../devices/usb1/1-1/1-1:1.0 "$tmp/sys/bus/usb/devices/1-1:1.0"
ln -s ../../../devices/usb1/1-1/1-1:1.1 "$tmp/sys/bus/usb/devices/1-1:1.1"
IPCTOOL_ROOT="$tmp" sh "$tool" > "$tmp/out"
grep -qx 'CPU model: Test CPU' "$tmp/out"
grep -qx 'Logical CPUs: 2' "$tmp/out"
grep -qx 'Machine: virtual' "$tmp/out"
grep -qx 'Memory total: 12345 kB' "$tmp/out"
grep -qx 'Build ID: test-build' "$tmp/out"
grep -qx '  1-1: 1234:abcd unknown / Camera' "$tmp/out"
[ "$(grep -c '1234:abcd' "$tmp/out")" = 1 ]
if IPCTOOL_ROOT="$tmp" sh "$tool" --anything >/dev/null 2>&1; then exit 1; fi
mkdir "$tmp/empty"
IPCTOOL_ROOT="$tmp/empty" sh "$tool" > "$tmp/out"
grep -qx 'CPU model: unknown' "$tmp/out"
grep -qx 'Machine: unknown' "$tmp/out"
grep -qx 'Build ID: unknown' "$tmp/out"
grep -qx '  unknown (USB sysfs unavailable)' "$tmp/out"
echo 'ipctool fixtures passed'
