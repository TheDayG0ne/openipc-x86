#!/bin/sh
# Read-only x86 diagnostic report. IPCTOOL_ROOT is for offline fixtures.
if [ "$#" -gt 0 ]; then
    echo 'Usage: ipctool (diagnostic report only)' >&2
    exit 2
fi
root=${IPCTOOL_ROOT:-}
value() {
    if [ -r "$1" ]; then
        IFS= read -r v < "$1" || :
        [ -n "$v" ] && { printf '%s' "$v"; return; }
    fi
    printf unknown
}
cpu_field() {
    if [ -r "$root/proc/cpuinfo" ]; then
        awk -F: -v key="$1" '$1 ~ "^[ \t]*" key "[ \t]*$" {sub(/^[ \t]+/, "", $2); if ($2 != "") {print $2; exit}}' "$root/proc/cpuinfo"
    fi
}
release_field() {
    if [ -r "$root/usr/lib/os-release" ]; then
        # Do not source this file: it is data, not shell code.
        awk -v key="$1" 'index($0,key "=")==1 {v=substr($0,length(key)+2); gsub(/^"|"$/, "", v); result=v} END {if (result != "") print result; else print "unknown"}' "$root/usr/lib/os-release"
    else
        echo unknown
    fi
}
model=$(cpu_field 'model name'); vendor=$(cpu_field vendor_id)
count=$(awk -F: '$1 ~ /^[ \t]*processor[ \t]*$/ {n++} END {if(n) print n; else print "unknown"}' "$root/proc/cpuinfo" 2>/dev/null) || count=unknown
[ -n "$count" ] || count=unknown
flags=$(cpu_field flags)
case " $flags " in *' hypervisor '*) machine=virtual;; *) machine=unknown;; esac
printf 'OpenIPC-x86 diagnostic report\n'
printf 'CPU model: %s\nCPU vendor: %s\nLogical CPUs: %s\n' "${model:-unknown}" "${vendor:-unknown}" "$count"
printf 'CPU MHz (first logical CPU): %s\n' "$(cpu_field 'cpu MHz' | awk 'NF {print; found=1} END {if(!found) print "unknown"}')"
printf 'Machine: %s\n' "$machine"
printf 'DMI system vendor: %s\n' "$(value "$root/sys/class/dmi/id/sys_vendor")"
printf 'DMI product: %s\n' "$(value "$root/sys/class/dmi/id/product_name")"
printf 'Memory total: %s\n' "$(awk '/^MemTotal:/ {print $2 " " $3; found=1; exit} END {if(!found) print "unknown"}' "$root/proc/meminfo" 2>/dev/null || echo unknown)"
printf 'OpenIPC version: %s\nBuild ID: %s\nBuild SHA: %s\nBuild platform: %s\n' "$(release_field OPENIPC_VERSION)" "$(release_field BUILD_ID)" "$(release_field BUILD_SHA)" "$(release_field BUILD_PLATFORM)"
printf 'USB UVC devices:\n'
usb="$root/sys/bus/usb/devices"
if [ ! -d "$usb" ] || [ ! -r "$usb" ]; then
    echo '  unknown (USB sysfs unavailable)'
else
    found=0
    for iface in "$usb"/*:*; do
        [ -d "$iface" ] || continue
        class=$(value "$iface/bInterfaceClass")
        [ "$class" = 0e ] || [ "$class" = 0E ] || continue
        # The interface symlink resolves under its USB device.
        real=$(readlink -f "$iface" 2>/dev/null) || real=
        [ -n "$real" ] || continue
        device=${real%/*}
        # Report each VideoControl interface, not every streaming interface.
        subclass=$(value "$iface/bInterfaceSubClass")
        [ "$subclass" = 01 ] || continue
        found=1
        printf '  %s: %s:%s %s / %s\n' "${device##*/}" "$(value "$device/idVendor")" "$(value "$device/idProduct")" "$(value "$device/manufacturer")" "$(value "$device/product")"
    done
    [ "$found" = 1 ] || echo '  none detected (or USB interface information unavailable)'
fi
