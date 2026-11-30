#!/usr/bin/env python3
"""Run in a disposable Linux container; synthetic EULA and shadow only."""
import os, pathlib, pty, select, subprocess, tempfile, time

source = (pathlib.Path(__file__).resolve().parents[1] / 'board/overlay/usr/sbin/openipc-console-claim').read_text()
with tempfile.TemporaryDirectory() as tmp:
    root = pathlib.Path(tmp)
    (root / 'bin').mkdir()
    shadow = root / 'shadow'
    eula = root / 'eula'
    lock = root / 'lock'
    record = root / 'record'
    script = source.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin', f'PATH={root}/bin:/usr/sbin:/usr/bin:/sbin:/bin')
    for a, b in [('/etc/shadow', shadow), ('/usr/share/openipc/eula/eula.en.txt', eula), ('/run/openipc-claim.lock', lock), ('/etc/eula-accepted', record)]:
        script = script.replace(a, str(b))
    executable = root / 'claim'
    executable.write_text(script)
    passwd = root / 'bin/passwd'
    passwd.write_text(f'#!/bin/sh\nprintf "root:\\$6\\$synthetic:1:2:3:4:5:6:7\\n" > "{shadow}"\n')
    passwd.chmod(0o755)
    eula.write_text('Version 1.0,\nSynthetic terms, not real consent.\n')
    def run(answer):
        master, slave = pty.openpty()
        proc = subprocess.Popen(['/bin/sh', str(executable)], stdin=slave, stdout=slave, stderr=slave, start_new_session=True)
        os.close(slave)
        out = b''
        deadline = time.monotonic() + 8
        sent = False
        while proc.poll() is None and time.monotonic() < deadline:
            if select.select([master], [], [], .2)[0]:
                try: out += os.read(master, 4096)
                except OSError: break
                if b'or "quit"' in out and not sent:
                    os.write(master, answer.encode() + b'\n'); sent = True
        try: proc.wait(timeout=3)
        finally:
            if proc.poll() is None: proc.kill()
            os.close(master)
        return proc.returncode, out
    shadow.write_text('root::1:2:3:4:5:6:7\n')
    assert run('quit')[0] != 0 and shadow.read_text().startswith('root::') and not record.exists()
    assert run('I agree')[0] == 0 and shadow.read_text().startswith('root:$6$')
    assert record.read_text().startswith('1.0 en console ')
    record.unlink()
    assert run('I agree')[0] != 0 and not record.exists()
    shadow.write_text('root::bad\n')
    assert run('I agree')[0] != 0 and not record.exists()
    print('console claim tests passed (synthetic consent only)')
