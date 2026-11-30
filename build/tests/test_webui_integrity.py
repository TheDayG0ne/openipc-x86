import os
import pathlib
import shutil
import subprocess
import tempfile
import unittest


ENTRY = pathlib.Path(__file__).resolve().parents[1] / 'buildroot-entrypoint.sh'


def shell():
    if os.name == 'nt':
        git_exec = subprocess.check_output(['git', '--exec-path'], text=True).strip()
        return str(pathlib.Path(git_exec).parents[2] / 'bin' / 'bash.exe')
    return shutil.which('sh')


class WebuiIntegrityTest(unittest.TestCase):
    def test_integrity_checks_observe_build_output(self):
        entry = ENTRY.read_text(encoding='utf-8')
        checks = entry.split(' -j"${JOBS:-2}" all\n', 1)[1].split("grep -q '^  web_enable_static", 1)[0]
        self.assertNotIn('cp -a', checks)
        self.assertNotIn('rm -rf', checks)
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            source = root / 'source'
            target = root / 'target'
            (source / 'cgi-bin').mkdir(parents=True)
            (source / 'index.html').write_text('page')
            (source / 'cgi-bin' / 'test.cgi').write_text('cgi')
            (target / 'usr/share').mkdir(parents=True)
            shutil.copytree(source, target / 'usr/share/divinus-webui')
            (target / 'var/www').mkdir(parents=True)
            shutil.copy(source / 'index.html', target / 'var/www/index.html')
            # Git Bash translates this Windows path into its POSIX namespace.
            if os.name == 'nt':
                root_arg = subprocess.check_output([shell(), '-c', 'cygpath -u "$1"', '_', str(root)], text=True).strip()
            else:
                root_arg = str(root)
            script = checks.replace('/work/divinus-webui/www', '"$1/source"').replace('/work/output/target', '"$1/target"')
            # Keep parameter expansion syntactically valid after path replacement.
            script = script.replace('${source#"$1/source"/}', '${source#"$1"/source/}')
            def run():
                return subprocess.run([shell(), '-eu', '-c', script, '_', root_arg], capture_output=True, text=True)
            self.assertEqual(run().returncode, 0)
            cgi = target / 'usr/share/divinus-webui/cgi-bin/test.cgi'
            cgi.write_text('changed')
            self.assertNotEqual(run().returncode, 0)
            self.assertEqual(cgi.read_text(), 'changed')
            cgi.write_text('cgi')
            (target / 'var/www/index.html').write_text('changed')
            self.assertNotEqual(run().returncode, 0)
            (target / 'var/www/index.html').write_text('page')
            (target / 'var/www/cgi-bin').mkdir()
            self.assertNotEqual(run().returncode, 0)


if __name__ == '__main__':
    unittest.main()
