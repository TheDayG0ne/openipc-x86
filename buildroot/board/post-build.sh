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
# SSH is part of the x86 image; fail the build if its daemon or boot hook is missing.
[ -x "$1/usr/sbin/dropbear" ] && [ -x "$1/etc/init.d/S50dropbear" ]
# O_NOFOLLOW requires a real document root, not a /var/www symlink.
[ -d "$1/var/www" ] && [ ! -L "$1/var/www" ]

# Enforce exactly one Divinus init hook after packages and overlays are installed.
: "${BR2_CONFIG:?Buildroot configuration is required}"
if grep -qx 'BR2_PACKAGE_DIVINUS_MULTI=y' "$BR2_CONFIG"; then
    rm -f "$1/etc/init.d/S95divinus"
    [ -f "$1/etc/init.d/S95divinus-multi" ] && [ -x "$1/etc/init.d/S95divinus-multi" ]
elif grep -qx 'BR2_PACKAGE_DIVINUS=y' "$BR2_CONFIG"; then
    rm -f "$1/etc/init.d/S95divinus-multi"
    [ -f "$1/etc/init.d/S95divinus" ] && [ -x "$1/etc/init.d/S95divinus" ]
fi
