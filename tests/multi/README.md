# Four synthetic streams in an isolated test VM

This procedure is explicit and opt-in. The installed
`buildroot/package/divinus-multi/divinus-multi.conf` remains a physical-camera
configuration with `MULTI_TEST_SOURCE_MODE=0`; do not replace it with the test
configuration in production.

## Test configuration

`test-vm-divinus-multi.conf` starts four worker processes with synthetic source
mode enabled. Each worker is generated from `test-vm-divinus.yaml`, configured
for H.264 at 640x480/30 fps, with RTSP enabled on ports 18555--18558. The
central process uses HTTP 18080 and RTSP 18554. ONVIF is explicitly disabled in
the fixture because the multi-camera launcher does not implement shared
WS-Discovery. Validate ONVIF separately with the existing ONVIF tests if needed;
do not infer ONVIF discovery from the launcher manifest.

Copy both test files into the VM (or bind-mount them), then run:

```sh
install -m 600 test-vm-divinus-multi.conf /run/divinus-test/multi.conf
install -m 600 test-vm-divinus.yaml /run/divinus-test/divinus.yaml
CONF=/run/divinus-test/multi.conf \
TEMPLATE=/run/divinus-test/divinus.yaml \
BASE=/run/divinus-test/base \
PIDS=/run/divinus-test/pids \
RUNTIME=/run/divinus-test/runtime \
DAEMON=/usr/bin/divinus \
/etc/init.d/S95divinus-multi start
```

Stop it with the same paths and explicit configuration variables:

```sh
CONF=/run/divinus-test/multi.conf \
BASE=/run/divinus-test/base \
PIDS=/run/divinus-test/pids \
RUNTIME=/run/divinus-test/runtime \
/etc/init.d/S95divinus-multi stop
```

Expected RTSP endpoints are `rtsp://VM_ADDRESS:18555/`, through
`rtsp://VM_ADDRESS:18558/`, subject to the Divinus RTSP path contract. The
manifest is `/run/divinus-test/runtime/cameras.manifest`; it must contain four
`source_kind=test` entries. The central process must not receive synthetic
video.

## Tests

From a POSIX shell with `mktemp`, `awk`, `/proc`, and `sleep`:

```sh
tests/multi/test_launcher.sh
```

This is a launcher/config-generation policy test using a fake daemon. It checks
physical mode remains opt-in, synthetic mode reaches all four workers only,
worker RTSP settings, H.264/640x480/30 configuration, manifest source kinds,
rollback, locking, and stop behavior. It does not prove that a built Divinus
binary produces decodable media or that ONVIF discovery works.

For actual VM media validation, use the separately built x86 Divinus binary and
an RTSP client/FFmpeg against all four worker ports. Record ONVIF results
separately; no production deployment or automatic enablement is implied.
