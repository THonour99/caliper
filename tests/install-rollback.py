"""Exercise real installers with disposable homes, tools and package copies (Python 3.8+)."""
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = os.name == 'nt'


def snapshot(root, ignore_ps_cache=False):
    result = {}
    for path in root.rglob('*'):
        rel = path.relative_to(root)
        if ignore_ps_cache and tuple(p.lower() for p in rel.parts[:5]) == (
            'appdata', 'local', 'microsoft', 'windows', 'powershell'
        ):
            continue
        mode = path.lstat().st_mode
        data = path.read_bytes() if stat.S_ISREG(mode) else None
        result[rel] = mode, data
    return result


class Rollback(unittest.TestCase):
    def exercise(self, ps, case):
        with tempfile.TemporaryDirectory(dir=ROOT, prefix='.rollback-') as work:
            self.prepare(Path(work), ps)
            case()

    def prepare(self, base, ps):
        self.ps = ps
        self.kit, self.home, tools, self.temp = (base / n for n in ('kit', 'test home', 'bin', 'tmp'))
        for folder in (self.kit, self.home, tools, self.temp):
            folder.mkdir()
        for name in ('skills', 'scripts', 'roles', 'herdr-templates'):
            shutil.copytree(ROOT / name, self.kit / name)
        for name in ('VERSION', 'install.sh', 'install.ps1'):
            shutil.copyfile(ROOT / name, self.kit / name)
        self.skill = self.home / '.agents/skills/caliper'
        self.init_skill = self.home / '.agents/skills/caliper-init'
        self.legacy = self.skill.with_name('hc-multi-model-dev')
        self.tpl = self.home / ('appdata' if ps else '.config') / 'herdr-core/templates'
        self.agy = self.home / '.gemini/antigravity-cli'
        self.codex = self.home / '.codex'
        env = {k: v for k, v in os.environ.items() if k.upper() in
               ('SYSTEMROOT', 'WINDIR', 'COMSPEC', 'PATHEXT', 'SYSTEMDRIVE', 'OS')}
        env.update(HOME=str(self.home), USERPROFILE=str(self.home), APPDATA=str(self.home / 'appdata'),
                   LOCALAPPDATA=str(self.home / 'local'),
                   TEMP=str(self.temp), TMP=str(self.temp), TMPDIR=str(self.temp),
                   CALIPER_PROFILE='gemini-gpt', CALIPER_AGY_TITLE='1', CALIPER_AGY_ALLOW_HC='1',
                   CALIPER_CODEX_ALLOW_HC='1', CALIPER_CODEX_AGENTS='1',
                   TEST_PYTHON=sys.executable, PYTHONDONTWRITEBYTECODE='1')
        self.env = env
        if ps:
            # Windows PowerShell creates roaming and local startup cache dirs under USERPROFILE.
            (self.home / 'AppData/Roaming').mkdir(parents=True)
            (self.home / 'AppData/Local/Microsoft/Windows/PowerShell').mkdir(parents=True)
            env['PATH'] = str(tools) + ';' + env['SYSTEMROOT'] + r'\System32'
            for tool in ('hc', 'codex', 'agy', 'sh'):
                (tools / (tool + '.cmd')).write_bytes(b'@echo fake-%~n0 %*\r\n')
            (tools / 'python.cmd').write_bytes(b'@"%TEST_PYTHON%" %*\r\n')
            self.cmd = [shutil.which('powershell.exe'), '-NoProfile', '-NonInteractive', '-ExecutionPolicy',
                        'Bypass', '-File', 'install.ps1', '-NonInteractive']
        else:
            if WINDOWS:
                cygpath = Path(shutil.which('cygpath') or Path(shutil.which('git')).parents[1] / 'usr/bin/cygpath.exe')
                bash = cygpath.with_name('bash.exe')
                self.assertTrue(cygpath.is_file() and bash.is_file())
                env['PATH'] = str(tools) + ';' + str(cygpath.parent)
            else:
                bash = shutil.which('bash')
                env['PATH'] = str(tools) + ':/usr/bin:/bin'
            # Keep the Python branch deterministic even when /usr/bin/node exists.
            if not WINDOWS and Path('/usr/bin/node').exists():
                for name in ('awk', 'cat', 'chmod', 'cmp', 'cp', 'dirname', 'find', 'grep', 'gzip', 'head', 'mkdir', 'tar',
                             'mktemp', 'mv', 'rm', 'rmdir', 'sed', 'sha256sum', 'shasum', 'stat', 'tr'):
                    if shutil.which(name):
                        (tools / name).symlink_to(shutil.which(name))
                env['PATH'] = str(tools)
            for tool in ('hc', 'codex', 'agy', 'python3'):
                body = 'exec "$TEST_PYTHON" "$@"' if tool == 'python3' else 'echo fake-"$0" "$@"'
                (tools / tool).write_bytes(('#!/bin/sh\n' + body + '\n').encode())
                (tools / tool).chmod(0o755)
            self.cmd = [bash, '--noprofile', '--norc', 'install.sh', '--yes']

    def install(self, failure, expected=None):
        before = snapshot(self.home, ignore_ps_cache=self.ps)
        result = subprocess.run(self.cmd, cwd=self.kit, env=self.env, stdin=subprocess.DEVNULL,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        out = result.stdout.decode(errors='replace')
        print(self.cmd[-2], 'exit', result.returncode, flush=True)
        if expected is not None:
            self.assertEqual(result.returncode, expected, out)
        self.assertNotIn('cleanup incomplete', out)
        self.assertNotIn('Rollback incomplete', out)
        self.assertFalse(list(self.home.rglob('.caliper-rollback*')), out[-800:])
        if failure:
            self.assertNotEqual(result.returncode, 0, out)
            after = snapshot(self.home, ignore_ps_cache=self.ps)
            changed = sorted(str(p) for p in before.keys() | after.keys() if before.get(p) != after.get(p))
            self.assertFalse(changed, f'{len(changed)} changed: {changed[:8]}\n{out[-600:]}')
            self.assertNotIn('Installation Complete', out)
        else:
            self.assertEqual(result.returncode, 0, out)
            for file in (self.skill / '.kit-config', self.init_skill / 'SKILL.md',
                         self.agy / 'settings.json', self.codex / 'AGENTS.md',
                         self.codex / 'rules/caliper.rules'):
                self.assertTrue(file.is_file(), out)
        self.assertFalse(list(self.temp.iterdir()))
        return out

    def fresh(self):
        self.fail_late()

    def redirected(self):
        dest = self.kit.parent / 'external'
        dest.mkdir()
        sentinel = dest / 'AGENTS.md'
        sentinel.write_bytes(b'untouched')
        if WINDOWS:
            subprocess.run([self.env['COMSPEC'], '/d', '/c', 'mklink', '/J', str(self.codex), str(dest)],
                           cwd=self.kit, env=self.env, check=True, stdout=subprocess.PIPE)
        else:
            self.codex.symlink_to(dest, target_is_directory=True)
        try:
            self.assertIn('linked path', self.install(True))
            self.assertEqual(list(dest.iterdir()), [sentinel])
            self.assertEqual(sentinel.read_bytes(), b'untouched')
        finally:
            if WINDOWS:
                self.codex.rmdir()
            else:
                self.codex.unlink()

    def hard_link(self):
        self.agy.mkdir(parents=True)
        original = self.agy / 'original'
        original.write_bytes(b'{}')
        os.link(original, self.agy / 'settings.json')
        self.assertIn('hard link', self.install(True))
        self.assertTrue(original.samefile(self.agy / 'settings.json'))

    def upgrade(self):
        self.install(False)
        for path in (self.legacy / 'scripts/old.sh', self.skill / 'scripts/hc-spawn.sh',
                     self.skill / 'scripts/custom-user.sh',
                     self.init_skill / 'custom-user.md',
                     self.skill / 'references/methods/deeper/obsolete.md',
                     self.skill / 'mine', self.tpl / 'grok-review.md', self.tpl / 'custom.md',
                     self.agy / 'settings.json.bak', self.codex / 'rules/herdr-multi-model-kit.rules',
                     self.codex / 'rules/caliper.rules', self.codex / 'AGENTS.md'):
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b'personal\r\n')
            path.chmod(0o600)
        (self.agy / 'settings.json').write_bytes(b'{"user":true}\n')
        (self.kit / 'VERSION').write_bytes(b'2.0.0\n')
        (self.kit / 'skills/caliper-init/SKILL.md').write_bytes(
            (self.kit / 'skills/caliper-init/SKILL.md').read_bytes() + b'\n<!-- upgraded -->\n'
        )
        self.env['CALIPER_MAIN_MODEL'] = 'test-model'
        self.fail_late()

    def fail_late(self):
        # Fail immediately after the last preference write in the disposable installer.
        entry = self.kit / self.cmd[-2]
        text = entry.read_text(encoding='ascii')
        marker = '    if ($hasHc) {' if self.ps else 'if [[ "$HAS_HC" -eq 1 ]]; then'
        self.assertEqual(text.count(marker), 1)
        fail = 'throw "late failure"' if self.ps else 'echo "late failure" >&2; exit 17'
        entry.write_bytes(text.replace(marker, fail + '\n' + marker).encode('ascii'))
        self.assertIn('late failure', self.install(True))

    def missing_role(self):
        self.install(False)
        (self.kit / 'roles/verifier.md').unlink()
        self.env['CALIPER_MAIN_MODEL'] = 'new-model'
        self.assertIn('verifier.md', self.install(True))

    def bad_settings(self):
        self.agy.mkdir(parents=True)
        (self.agy / 'settings.json').write_bytes(b'{')
        (self.agy / 'settings.json.bak').write_bytes(b'previous')
        self.install(True)

    def read_only(self):
        self.codex.mkdir()
        agents = self.codex / 'AGENTS.md'
        agents.write_bytes(b'personal\r\n')
        agents.chmod(stat.S_IREAD)
        try:
            self.assertIn('Refusing read-only file', self.install(True))
        finally:
            agents.chmod(stat.S_IWRITE)

    def interrupted(self):
        self.agy.mkdir(parents=True)
        (self.agy / 'settings.json').write_bytes(b'{}')
        entry = self.kit / 'install.sh'
        text = entry.read_bytes()
        marker = b'  TX_LOG+=("$kind" "$path" "$TX_PENDING")'
        self.assertEqual(text.count(marker), 1)
        signal = b'  if [[ $path == */settings.json ]]; then kill -TERM "$$"; fi'
        for replacement in (signal + b'\n' + marker, marker + b'\n' + signal):
            entry.write_bytes(text.replace(marker, replacement))
            self.assertIn('[ROLLBACK]', self.install(True, expected=143))

    def blocked_restore(self):
        # Simulate a concurrent directory at the destination. Do not remove it
        # to force a restore, and keep the user's original for manual recovery.
        self.skill.mkdir(parents=True)
        config = self.skill / '.kit-config'
        config.write_bytes(b'PROFILE=gemini-gpt\n')
        entry = self.kit / self.cmd[-2]
        if self.ps:
            marker = b'    if ($hasHc) {'
            block = (b'[IO.File]::Delete($configFile)\n[IO.Directory]::CreateDirectory($configFile) | Out-Null\n'
                     b'throw "restore blocked"')
        else:
            marker = b'if [[ "$HAS_HC" -eq 1 ]]; then'
            block = b'rm "$CONFIG_FILE" && mkdir "$CONFIG_FILE"\necho "restore blocked" >&2; exit 17'
        data = entry.read_bytes()
        self.assertEqual(data.count(marker), 1)
        entry.write_bytes(data.replace(marker, block + b'\n' + marker))
        result = subprocess.run(self.cmd, cwd=self.kit, env=self.env, stdin=subprocess.DEVNULL,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        out = result.stdout.decode(errors='replace')
        self.assertNotEqual(result.returncode, 0, out)
        self.assertIn('restore blocked', out)
        self.assertIn('incomplete', out)
        self.assertTrue(config.is_dir())
        backup, = self.skill.glob('.caliper-rollback*')
        self.assertIn(backup.name, out.replace('\r', '').replace('\n', ''))
        self.assertEqual((backup if self.ps else backup / 'original').read_bytes(), b'PROFILE=gemini-gpt\n')
        self.assertEqual(set(self.skill.iterdir()), {backup, config})
        for path in (self.agy, self.codex, self.tpl):
            self.assertFalse(path.exists(), path)

    def test_rollback(self):
        for ps in ([True, False] if WINDOWS else [False]):
            for case in (self.fresh, self.upgrade, self.missing_role, self.bad_settings, self.redirected, self.hard_link,
                         self.read_only if ps else self.interrupted, self.blocked_restore):
                with self.subTest(ps=ps, case=case.__name__):
                    self.exercise(ps, case)


if __name__ == '__main__':
    unittest.main()
