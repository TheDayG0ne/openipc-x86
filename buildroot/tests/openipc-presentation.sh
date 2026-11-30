#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
config="$root/buildroot/configs/openipc_x86_64_defconfig"
profile="$root/buildroot/board/overlay/etc/profile"
banner="$root/buildroot/board/overlay/etc/openipc_banner"
upstream="$root/sources/firmware/general/overlay/etc/openipc_banner"
sh -n "$profile"
[ "$(tr -d '\r' < "$banner")" = "$(tr -d '\r' < "$upstream")" ]
grep -qx 'BR2_TARGET_GENERIC_HOSTNAME="OpenIPC-x86"' "$config"
grep -qx 'BR2_TARGET_GENERIC_ISSUE="Welcome to OpenIPC"' "$config"
for setting in BR2_OPTIMIZE_S BR2_SSP_REGULAR BR2_RELRO_PARTIAL BR2_PACKAGE_IPCTOOL; do
    grep -qx "$setting=y" "$config"
done
grep -q 'IPCTOOL_POST_INSTALL_TARGET_HOOKS += X86_IPCTOOL_INSTALL_BINARY' "$root/buildroot/external.mk"
grep -q '/usr/bin/ipctool' "$root/buildroot/external.mk"
if grep -Eq 'fw_printenv|curl|wget' "$profile"; then
    echo 'Unexpected camera or download dependency in x86 profile' >&2
    exit 1
fi
printf '%s\n' 'OpenIPC presentation static checks passed'
