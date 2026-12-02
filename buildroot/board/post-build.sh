#!/bin/sh
set -eu
# The firmware post-build hook rewrites legacy CGI tombstones. Preserve our
# original WebUI reference tree outside the public document root after it runs.
webui_source="$(dirname "$BR2_EXTERNAL_X86_PATH")/divinus-webui/www"
[ -d "$webui_source" ] && [ ! -L "$1/usr/share/divinus-webui" ]
rm -rf "$1/usr/share/divinus-webui"
mkdir -p "$1/usr/share/divinus-webui"
cp -a "$webui_source/." "$1/usr/share/divinus-webui/"
# Enable static files and authentication in the installed Divinus configuration.
config="$1/etc/divinus.yaml"
for key in web_enable_static web_enable_auth; do
    [ "$(grep -c "^  $key: false$" "$config")" -eq 1 ]
    sed -i "s/^  $key: false$/  $key: true/" "$config"
    grep -q "^  $key: true$" "$config"
done
[ "$(grep -c '^  web_auth_skiplocal: true$' "$config")" -eq 1 ]
sed -i 's/^  web_auth_skiplocal: true$/  web_auth_skiplocal: false/' "$config"
# x86 UVC cannot provide continuous MJPEG or OSD; fail closed in the shipped config.
[ "$(grep -c '^  enable: true$' "$config")" -ge 2 ]
sed -i '/^osd:/,/^[^ ]/ s/^  enable: true$/  enable: false/' "$config"
sed -i '/^mjpeg:/,/^[^ ]/ s/^  enable: true$/  enable: false/' "$config"
[ "$(sed -n '/^osd:/,/^[^ ]/p' "$config" | grep -c '^  enable: false$')" -eq 1 ]
[ "$(sed -n '/^mjpeg:/,/^[^ ]/p' "$config" | grep -c '^  enable: false$')" -eq 1 ]
# Keep the same EULA documents as OpenIPC's Majestic package without installing
# its incompatible camera binary or init scripts.
eula_source="$BR2_EXTERNAL_GENERAL_PATH/package/majestic/overlay/usr/share/openipc/eula"
[ -s "$eula_source/eula.en.txt" ]
mkdir -p "$1/usr/share/openipc/eula"
cp -a "$eula_source/." "$1/usr/share/openipc/eula/"
# tty1 runs the claim-only prompt until a password exists, then starts getty.
claim="$1/usr/sbin/openipc-console-claim"
[ -f "$claim" ] && [ ! -L "$claim" ]
chmod 755 "$claim"
[ -f "$1/etc/inittab" ] && [ ! -L "$1/etc/inittab" ]
[ "$(grep -c '^tty1::respawn:.*getty' "$1/etc/inittab")" -eq 1 ]
sed -i 's|^tty1::respawn:.*getty.*$|tty1::respawn:/usr/sbin/openipc-console-claim --tty1|' "$1/etc/inittab"
[ "$(grep -c '^tty1:' "$1/etc/inittab")" -eq 1 ]
# No other getty may reach BusyBox login with an empty shadow password.
[ "$(grep -c '::respawn:.*getty' "$1/etc/inittab" || true)" -eq 0 ]
# Firmware's claim shell can release an unauthenticated session after a race;
# x86 uses the separate tty1 flow and ordinary, authenticated shell instead.
[ "$(grep -c '^root:x:0:0:.*:/bin/sh$' "$1/etc/passwd")" -eq 1 ]
# Standard Buildroot Dropbear does not enable blank-password authentication.
# Fail closed if an init hook or defaults add that option or preinstall keys.
[ -x "$1/usr/sbin/dropbear" ] && [ -x "$1/etc/init.d/S50dropbear" ]
! grep -Eq "(^|[[:space:]\"'])-B([[:space:]\"']|$)" "$1/etc/init.d/S50dropbear"
if [ -f "$1/etc/default/dropbear" ]; then
    ! grep -Eq "(^|[[:space:]\"'])-B([[:space:]\"']|$)" "$1/etc/default/dropbear"
fi
[ ! -s "$1/root/.ssh/authorized_keys" ]
# O_NOFOLLOW requires a real document root, not a /var/www symlink.
[ -d "$1/var/www" ] && [ ! -L "$1/var/www" ]

# Install the OpenIPC system info fetcher: neofetch-style block with the OpenIPC
# logo, fed by ipctool (ARM camera reports or the native x86 survey).
ipcfetch_source=/work/ipcfetch
[ -f "$ipcfetch_source/ipcfetch" ]
[ -f "$ipcfetch_source/neofetch" ]
[ -f "$ipcfetch_source/logo/openipc.ascii" ]
install -D -m 0755 "$ipcfetch_source/ipcfetch" "$1/usr/bin/ipcfetch"
install -D -m 0755 "$ipcfetch_source/neofetch" "$1/usr/bin/neofetch"
install -D -m 0644 "$ipcfetch_source/logo/openipc.ascii" "$1/usr/share/openipc/ipcfetch/openipc.ascii"
# Enforce exactly one Divinus init hook after packages and overlays are installed.
: "${BR2_CONFIG:?Buildroot configuration is required}"
if grep -qx 'BR2_PACKAGE_DIVINUS_MULTI=y' "$BR2_CONFIG"; then
    rm -f "$1/etc/init.d/S95divinus"
    [ -f "$1/etc/init.d/S95divinus-multi" ] && [ -x "$1/etc/init.d/S95divinus-multi" ]
elif grep -qx 'BR2_PACKAGE_DIVINUS=y' "$BR2_CONFIG"; then
    rm -f "$1/etc/init.d/S95divinus-multi"
    [ -f "$1/etc/init.d/S95divinus" ] && [ -x "$1/etc/init.d/S95divinus" ]
fi
