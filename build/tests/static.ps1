$ErrorActionPreference = 'Stop'
$build = Split-Path -Parent $PSScriptRoot
$repo = Split-Path -Parent $build
$entry = Get-Content -Raw (Join-Path $build 'buildroot-entrypoint.sh')
$runner = Get-Content -Raw (Join-Path $build 'build.ps1')
if (-not $entry.Contains('4235e198768df7d2696f49f28b090c08fed79954') -or -not $entry.Contains('c9620ac37e658d177821be85b4c9484e71e19710')) { throw 'Missing Buildroot tag or peeled commit pin' }
$submodules = @('sources/divinus', 'sources/firmware', 'sources/divinus-webui')
foreach ($path in $submodules) {
    $record = @(git -C $repo ls-files --stage -- $path)
    if ($LASTEXITCODE -ne 0 -or $record.Count -ne 1 -or $record[0] -notmatch "^160000 [0-9a-f]{40} 0\s+$([regex]::Escape($path))$") { throw "Missing or unmerged gitlink for $path`: $record" }
    $url = git -C $repo config -f .gitmodules --get "submodule.$path.url"
    if ($LASTEXITCODE -ne 0 -or $url -notmatch '^https://github\.com/') { throw "Missing public URL for $path" }
}
if ($runner -notmatch 'submodule update --init --recursive' -or $runner -notmatch '\$\{repo\}:/repo:ro') { throw 'Missing submodule initialization or read-only checkout' }
if ($runner -match 'docker\s+(?:volume\s+(?:rm|prune)|system\s+prune)' -or $runner -notmatch 'NewGuid' -or $runner -notmatch 'docker cp') { throw 'Unexpected container lifecycle' }
if ($entry -match 'BUILDROOT_X86_URL|OVERLAY_X86_URL|DISK_IMAGE_X86_URL') { throw 'Obsolete external URL setting' }
$config = Get-Content -Raw (Join-Path $repo 'buildroot/configs/openipc_x86_64_defconfig')
if ($config -notmatch 'BR2_TARGET_ROOTFS_SQUASHFS=y' -or $config -notmatch 'BR2_EXTERNAL_X86_PATH\)/overlay-x86' -or $entry -notmatch '/repo/overlay/overlay/') { throw 'Missing squashfs or overlay integration' }
if ($runner -notmatch 'rootfs\.squashfs' -or $runner -notmatch 'bzImage') { throw 'Missing artifact export' }
$package = Get-Content -Raw (Join-Path $repo 'buildroot/package/divinus-webui/divinus-webui.mk')
$external = Get-Content -Raw (Join-Path $repo 'buildroot/external.mk')
if ($config -notmatch 'BR2_PACKAGE_DIVINUS_WEBUI=y' -or $external -notmatch 'package/\*/\*\.mk' -or $package -notmatch '\$\(eval \$\(generic-package\)\)' -or $package -notmatch '/var/www' -or $package -notmatch 'cp -a \$\(@D\)/www/\.' -or $package -notmatch 'rm -rf \$\(TARGET_DIR\)/var/www/cgi-bin') { throw 'Missing WebUI Buildroot integration' }
if ($config -notmatch 'board/post-build.sh' -or $entry -notmatch '/repo/sources/divinus-webui/' -or $entry -notmatch 'cmp ' -or $entry -notmatch '/var/www/' -or $entry -notmatch 'web_enable_auth: true') { throw 'Missing WebUI staging, configuration or asset checks' }
if ($config -notmatch 'BR2_TARGET_GENERIC_GETTY=y' -or $config -notmatch 'BR2_TARGET_GENERIC_GETTY_PORT="tty1"' -or $config -notmatch 'BR2_SYSTEM_DHCP="eth0"') { throw 'Missing virtual terminal getty or VM DHCP configuration' }
$fragment = Get-Content -Raw (Join-Path $repo 'buildroot/board/linux.fragment')
$post = Get-Content -Raw (Join-Path $repo 'buildroot/board/post-build.sh')
if ($config -notmatch 'BR2_LINUX_KERNEL_CUSTOM_CMDLINE="console=tty0"' -or $fragment -notmatch 'CONFIG_VT=y' -or $fragment -notmatch 'CONFIG_VT_CONSOLE=y' -or $fragment -notmatch 'CONFIG_VGA_CONSOLE=y' -or $post -notmatch 'mjpeg' -or $post -notmatch 'osd') { throw 'Missing x86 virtual console/VGA or unsupported feature guards' }
Write-Host 'Static checks passed.'
