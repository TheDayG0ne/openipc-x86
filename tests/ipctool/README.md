# x86 ipctool

Run `sh tests/ipctool/test.sh` on Linux with standard shell utilities. The fixtures
exercise CPU, hypervisor flag, memory, release metadata, UVC interface grouping,
missing data and argument rejection. They do not replace a real guest/USB test.

The report is read-only and intentionally does not implement ARM ipctool commands.
A hypervisor CPU flag establishes a virtual guest; its absence does not prove a
physical machine, so the result is `unknown`. UVC detection uses USB VideoControl
interfaces in sysfs, not all V4L2 devices. No detected interface is not proof that
no camera exists (drivers, permissions and sysfs visibility matter). Build metadata
comes from the firmware post-build `usr/lib/os-release`; local/default values are
reported as generated, not asserted to identify a source commit. `IPCTOOL_ROOT`
redirects proc/sys/release reads for offline tests.

The x86 post-build hook installs `/usr/bin/ipctool` and replaces the firmware's
`/usr/sbin/ipctool` alias after package/overlay installation. The container builder
checks both in the final target. A full image build and boot are still needed to
verify the produced filesystem and actual devices.
