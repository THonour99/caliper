"""Exercise the scope CLI in disposable real worktrees. Run with python tests/scope.py."""
import concurrent.futures
import json
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/hc-scope.py'


class Scope(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=ROOT, prefix='.scope-')
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.repo = self.base / 'repo with spaces'
        self.repo.mkdir()
        self.env = {k: v for k, v in os.environ.items() if not k.upper().startswith('GIT_')}
        self.env.update(GIT_CEILING_DIRECTORIES=str(self.base), GIT_CONFIG_GLOBAL=os.devnull,
                        GIT_CONFIG_NOSYSTEM='1', PYTHONIOENCODING='utf-8', TMPDIR=temp.name,
                        TEMP=temp.name, TMP=temp.name)
        self.git('init', '-q')
        for name in ('a', 'b', 'delete', 'gone'):
            (self.repo / name).write_bytes(b'base')
        (self.repo / '.gitignore').write_bytes(b'ignored\n.cache/\n')
        self.git('add', 'a', 'b', 'delete', 'gone', '.gitignore')
        self.git('-c', 'user.name=Scope', '-c', 'user.email=test@example.invalid', 'commit', '-qm', 'base')

    def git(self, *args):
        return subprocess.check_output(['git', *args], cwd=self.repo, env=self.env, timeout=20)

    def run_cli(self, op, value, cwd=None, ok=True):
        flag = '--whitelist' if op == 'prepare' else '--scope'
        call = [sys.executable, '-B', str(SCRIPT), op, '--cwd', str(cwd or self.repo), flag, str(value)]
        result = subprocess.run(call, cwd=self.base, env=self.env, capture_output=True, timeout=30)
        self.assertEqual(result.returncode, 0 if ok else 2, (call, result.stdout, result.stderr))
        if not ok:
            self.assertFalse(result.stdout)
            self.assertIn(b'error:', result.stderr)
        return result.stdout.decode('utf-8')

    def prepare(self, names, cwd=None):
        line, = self.run_cli('prepare', names, cwd).splitlines()
        path = Path(line)
        self.assertTrue(path.is_absolute() and path.is_dir())
        self.assertFalse((path / '.git').exists())
        return path

    def test_live_tree_and_round_trip(self):
        repo = self.repo
        (repo / 'a').write_bytes(b'staged')
        self.git('add', 'a')
        (repo / 'a').write_bytes(b'local\r\n\x00')
        (repo / 'gone').unlink()
        (repo / 'context').write_bytes(b'untracked')
        (repo / 'context').chmod(0o444)
        self.addCleanup((repo / 'context').chmod, 0o644)
        (repo / 'ignored').write_bytes(b'private')
        (repo / 'node_modules').mkdir()
        (repo / 'node_modules/large').touch()
        index, head = (repo / '.git/index').read_bytes(), self.git('rev-parse', 'HEAD')
        new = 'src/new 文件'
        work = self.prepare('a, delete, ' + new)
        self.assertEqual({p.name for p in work.iterdir()}, {'.gitignore', 'a', 'b', 'context', 'delete'})
        self.assertEqual((work / 'a').read_bytes(), b'local\r\n\x00')
        self.assertEqual((work / 'context').read_bytes(), b'untracked')
        self.assertFalse((work / 'a').samefile(repo / 'a'))
        discovery = subprocess.run(['git', 'rev-parse', '--git-dir'], cwd=work, env=self.env, capture_output=True)
        self.assertNotEqual(discovery.returncode, 0)
        (work / 'a').write_bytes(b'edited')
        (work / 'delete').unlink()
        (work / new).parent.mkdir()
        (work / new).write_bytes(b'\xff\x00')
        (repo / 'b').write_bytes(b'unrelated')
        self.assertEqual(json.loads(self.run_cli('check', work)), ['a', 'delete', new])
        self.assertEqual((repo / 'a').read_bytes(), b'local\r\n\x00')
        self.assertTrue((repo / 'delete').is_file())
        self.assertFalse((repo / new).exists())
        self.run_cli('apply', work)
        self.assertFalse(work.exists())
        self.assertEqual((repo / 'a').read_bytes(), b'edited')
        self.assertEqual((repo / 'b').read_bytes(), b'unrelated')
        self.assertFalse((repo / 'delete').exists())
        self.assertEqual((repo / new).read_bytes(), b'\xff\x00')
        self.assertEqual((repo / '.git/index').read_bytes(), index)
        self.assertEqual(self.git('rev-parse', 'HEAD'), head)
        self.run_cli('apply', work, ok=False)

    def test_outside_changes_reject_entire_batch(self):
        work = self.prepare('a,delete')
        (work / 'a').write_bytes(b'wanted')
        (work / 'delete').unlink()
        for name in ('b', 'ignored', 'unexpected', '.git', '.scope.json'):
            with self.subTest(name=name):
                file = work / name
                file.write_bytes(b'outside')
                self.run_cli('check', work, ok=False)
                self.run_cli('apply', work, ok=False)
                self.assertEqual((self.repo / 'a').read_bytes(), b'base')
                self.assertTrue((self.repo / 'delete').exists())
                file.unlink()
        self.run_cli('apply', work, ok=False)  # b was removed
        self.run_cli('discard', work)
        self.assertFalse(work.exists())
        self.assertEqual((self.repo / 'b').read_bytes(), b'base')

    def test_conflicts_after_check(self):
        work = self.prepare('a,b,new')
        for name in ('a', 'b', 'new'):
            (work / name).write_bytes(b'worker')
        self.run_cli('check', work)
        for name in ('b', 'new'):
            file = self.repo / name
            file.write_bytes(b'user')
            self.run_cli('apply', work, ok=False)
            self.assertEqual(file.read_bytes(), b'user')
            self.assertEqual((self.repo / 'a').read_bytes(), b'base')
            file.unlink()
            if name == 'b':
                self.run_cli('apply', work, ok=False)
                file.write_bytes(b'base')
        self.run_cli('discard', work)

    def apply_with_race(self, work, inject):
        scope = runpy.run_path(str(SCRIPT))

        def wrap(operation):
            def run(src, dst, **kwargs):
                inject(Path(src), Path(dst))
                return operation(src, dst, **kwargs)
            return run

        with mock.patch.object(os, 'replace', wrap(os.replace)), \
                mock.patch.object(os, 'rename', wrap(os.rename)), \
                mock.patch.object(os, 'link', wrap(os.link)), \
                self.assertRaises((OSError, ValueError, RuntimeError)) as error:
            with scope['coordinator'](self.repo, False) as (store, secret):
                scope['finish'](self.repo, store, secret, 'apply', work)
        self.assertTrue(work.with_suffix('.json').exists())
        return str(error.exception)

    def test_save_before_backup(self):
        for name in ('a', 'delete'):
            with self.subTest(name=name):
                work = self.prepare(name)
                target = self.repo / name
                if name == 'delete':
                    (work / name).unlink()
                else:
                    (work / name).write_bytes(b'worker')

                def save(src, dst):
                    if src == target:
                        target.write_bytes(b'editor')

                self.assertIn('Original conflict', self.apply_with_race(work, save))
                self.assertEqual(target.read_bytes(), b'editor')
                self.assertFalse(list(work.parent.glob('publish-*')))
                self.run_cli('discard', work)

    def test_write_through_open_original(self):
        work = self.prepare('a,b')
        for name in ('a', 'b'):
            (work / name).write_bytes(b'worker')
        # Open the moved inode as publication starts. This also works on NTFS,
        # where opening the original before rename can deny the rename itself.
        held = []
        def save(src, dst):
            if src.parent.name != 'new':
                return
            if dst == self.repo / 'a':
                held.append((src.parent.parent / 'old' / 'a').open('r+b', buffering=0))
                self.addCleanup(held[0].close)
            if dst == self.repo / 'b':
                with held[0] as stream:
                    stream.write(b'editor')

        self.assertIn('Original conflict', self.apply_with_race(work, save))
        self.assertEqual((self.repo / 'a').read_bytes(), b'editor')
        self.assertEqual((self.repo / 'b').read_bytes(), b'base')
        self.assertEqual((work / 'a').read_bytes(), b'worker')
        self.assertFalse(list(work.parent.glob('publish-*')))

    def test_create_at_publication(self):
        for name in ('new', 'a'):
            with self.subTest(name=name):
                work = self.prepare(name)
                target = self.repo / name
                (work / name).write_bytes(b'worker')

                def create(src, dst):
                    if dst == target and src.parent.name == 'new':
                        with target.open('xb') as stream:
                            stream.write(b'editor')

                error = self.apply_with_race(work, create)
                self.assertEqual(target.read_bytes(), b'editor')
                if name == 'a':
                    backup, = work.parent.glob('publish-*/old/a')
                    self.assertEqual(backup.read_bytes(), b'base')
                    self.assertIn(str(backup), error)
                self.run_cli('discard', work)

    def test_rollback_preserves_edits_and_recreated_deletion(self):
        work = self.prepare('a,b,delete,new,z')
        for name in ('a', 'b', 'new', 'z'):
            (work / name).write_bytes(b'worker')
        (work / 'delete').unlink()

        def race(src, dst):
            if dst == self.repo / 'z':
                (self.repo / 'a').write_bytes(b'editor')
                dst.write_bytes(b'late')
            if dst == self.repo / 'delete':
                dst.write_bytes(b'recreated')

        error = self.apply_with_race(work, race)
        for name, data in [('a', b'editor'), ('b', b'base'), ('delete', b'recreated'), ('z', b'late')]:
            self.assertEqual((self.repo / name).read_bytes(), data)
        self.assertFalse((self.repo / 'new').exists())
        for name in ('a', 'delete'):
            backup, = work.parent.glob('publish-*/old/' + name)
            self.assertEqual(backup.read_bytes(), b'base')
            self.assertIn(str(backup), error)

    def test_save_at_rollback_move(self):
        work = self.prepare('a,b')
        for name in ('a', 'b'):
            (work / name).write_bytes(b'worker')
        target = self.repo / 'a'

        def race(src, dst):
            if src == self.repo / 'b':
                raise PermissionError('busy')
            if src == target and dst.parent.name != 'old':
                target.write_bytes(b'editor')

        error = self.apply_with_race(work, race)
        self.assertEqual(target.read_bytes(), b'editor')
        backup, = work.parent.glob('publish-*/old/a')
        self.assertIn(str(backup), error)
        self.assertEqual(backup.read_bytes(), b'base')

    def test_invalid_grants(self):
        (self.repo / 'src').mkdir()
        for value in ('', ' ', '.', '..', '/absolute', 'C:/x', r'\\host\x', 'a,/b', 'a,', 'a,,b',
                      '../x', r'src\..\x', 'src/./a', 'src//x', 'src/', 'src', '*', 'f?', '[ab]',
                      'a,A', 'a,a', 'src/a,src/a/b', '.GiT/config', 'src/.git/x', 'git~1/HEAD',
                      'foo:bar', 'NUL.txt', 'out.', 'ignored', 'line\nbreak'):
            with self.subTest(value=value):
                self.run_cli('prepare', value, ok=False)
        self.run_cli('prepare', 'a', cwd=self.base, ok=False)

    def test_admin_boundary(self):
        admin = self.repo / '.git'
        store = admin / 'caliper-scopes'
        self.run_cli('prepare', 'a', cwd=admin / 'objects', ok=False)
        fake = self.base / 'redirect'
        fake.mkdir()
        (fake / '.git').write_text('gitdir: ' + admin.as_posix() + '\n', encoding='utf-8')
        self.run_cli('prepare', 'a', cwd=fake, ok=False)
        self.assertFalse(store.exists())
        store.mkdir()
        victim = self.base / 'untouched'
        victim.write_bytes(b'keep')
        os.link(victim, store / '.git')
        self.run_cli('prepare', 'a', ok=False)
        self.assertEqual(victim.read_bytes(), b'keep')
        (store / '.git').unlink()
        work = self.prepare('a')
        self.run_cli('prepare', 'b', cwd=work, ok=False)
        self.run_cli('discard', work)

    def test_concurrent_reservations(self):
        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            one, two = pool.map(self.prepare, ['a', 'b'])
            self.assertNotEqual(one, two)
            self.run_cli('prepare', 'A', ok=False)
            self.run_cli('prepare', 'a/x', ok=False)
            (one / 'a').write_bytes(b'one')
            (two / 'b').write_bytes(b'two')
            self.assertEqual((two / 'a').read_bytes(), b'base')
            list(pool.map(lambda work: self.run_cli('apply', work), [one, two]))
        self.assertEqual((self.repo / 'a').read_bytes(), b'one')
        self.assertEqual((self.repo / 'b').read_bytes(), b'two')
        self.run_cli('discard', self.prepare('a,b'))

    def test_ownership_and_tamper(self):
        work = self.prepare('a')
        receipt = work.with_suffix('.json')
        data = receipt.read_bytes()
        other = self.repo / 'other'
        other.mkdir()
        fake = work.parent / ('0' * 32)
        fake.mkdir()
        fake.with_suffix('.json').write_bytes(data)
        for path in (self.repo, other, work.parent, fake, work / 'a'):
            self.run_cli('discard', path, ok=False)
            self.assertTrue(path.exists())
        self.run_cli('discard', work, cwd=other, ok=False)
        receipt.write_bytes(data.replace(b'"names": ["a"]', b'"names": ["b"]'))
        (work / 'b').write_bytes(b'forged')
        self.run_cli('apply', work, ok=False)
        self.run_cli('discard', work, ok=False)
        self.assertEqual((self.repo / 'b').read_bytes(), b'base')
        receipt.write_bytes(data)
        moved = work.rename(work.parent / 'moved')
        work.mkdir()
        self.run_cli('discard', work, ok=False)
        work.rmdir()
        moved.rename(work)
        self.run_cli('discard', work)
        self.assertTrue(fake.is_dir())

    def test_links(self):
        work = self.prepare('a,sub/file')
        victim = self.base / 'victim'
        victim.mkdir()
        (victim / 'file').write_bytes(b'safe')
        (work / 'a').unlink()
        os.link(victim / 'file', work / 'a')
        self.run_cli('apply', work, ok=False)
        (work / 'a').unlink()
        (work / 'a').write_bytes(b'worker')
        for parent in (self.repo, work):
            link = parent / 'sub'
            if os.name == 'nt':
                subprocess.run(['cmd.exe', '/d', '/c', 'mklink', '/J', str(link), str(victim)],
                               check=True, stdout=subprocess.PIPE)
            else:
                link.symlink_to(victim, target_is_directory=True)
            self.run_cli('apply', work, ok=False)
            if parent == self.repo:
                self.run_cli('prepare', 'sub/other', ok=False)
                link.rmdir() if os.name == 'nt' else link.unlink()
        self.run_cli('discard', work)
        self.assertEqual((victim / 'file').read_bytes(), b'safe')
        self.assertEqual((self.repo / 'a').read_bytes(), b'base')

    def test_linked_worktree_and_subdirectory(self):
        linked = self.base / 'linked'
        self.git('worktree', 'add', '-q', '--detach', str(linked), 'HEAD')
        child = linked / 'src'
        child.mkdir()
        (child / 'a').write_bytes(b'linked')
        (child / '.gitignore').write_bytes(b'/local-only\n')
        (child / 'local-only').touch()
        self.git('-C', str(linked), 'add', 'src/a')
        self.run_cli('prepare', 'local-only', cwd=child, ok=False)
        work = self.prepare('a', child)
        self.assertEqual({p.name for p in work.iterdir()}, {'a', '.gitignore'})
        self.assertEqual((work / 'a').read_bytes(), b'linked')
        self.run_cli('prepare', 'src/a', cwd=linked, ok=False)
        (work / 'a').write_bytes(b'new')
        self.run_cli('apply', work, child)
        self.assertEqual((child / 'a').read_bytes(), b'new')
        self.assertEqual((self.repo / 'a').read_bytes(), b'base')


if __name__ == '__main__':
    unittest.main(verbosity=2)
