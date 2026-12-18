"""Isolate a workspace-write worker. Run check/apply/discard from the trusted coordinator after it exits."""
import argparse
import hashlib
import hmac
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import stat
import subprocess
import sys
import tempfile
import unicodedata
from contextlib import contextmanager


GENERATED = {'.venv', 'venv', '__pycache__', '.pytest_cache', '.mypy_cache', '.ruff_cache',
             'node_modules', 'build', 'dist', 'target', 'coverage', '.next', '.tox'}
DEVICE = re.compile(r'(con|prn|aux|nul|conin\$|conout\$|com[0-9¹²³]|lpt[0-9¹²³])$', re.I)


def git(root, *args, data=None, codes=(0,)):
    env = {k: v for k, v in os.environ.items() if k.upper() not in
           ('GIT_DIR', 'GIT_WORK_TREE', 'GIT_COMMON_DIR', 'GIT_INDEX_FILE', 'GIT_PREFIX')}
    result = subprocess.run(['git', '--no-optional-locks', '-C', str(root), *args], input=data,
                            stdout=subprocess.PIPE, env=env)
    if result.returncode not in codes:
        raise ValueError('Git failed to inspect the working tree')
    return result.stdout.decode('utf-8')


def key(name):
    return unicodedata.normalize('NFC', name).casefold()


def validate(name):
    for part in name.split('/'):
        if (not part or part.endswith(('.', ' ')) or key(part) == '.git' or
                re.search(r'[\\:*?"<>|\x00-\x1f\x7f]|~[0-9]+(?:\.|$)', part) or
                DEVICE.fullmatch(part.split('.')[0].rstrip())):
            raise ValueError(f'Unsafe path: {name!r}')
    return name


def grants(csv):
    names = [validate(s.strip(' ').replace('\\', '/')) for s in csv.split(',')]
    if any('[' in s or ']' in s for s in names):
        raise ValueError('Expected literal file paths')
    return names


def reserve(active, root, names):
    for name in names:
        path = key((root / name).as_posix())
        if any(path == p or path.startswith(p + '/') or p.startswith(path + '/') for p in active):
            raise ValueError(f'Overlapping whitelist: {name}')
        active.add(path)


def inspect(path, directory=False):
    info = path.lstat()
    if (getattr(info, 'st_file_attributes', 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT or
            not (stat.S_ISDIR if directory else stat.S_ISREG)(info.st_mode) or
            (not directory and (info.st_nlink != 1 or info.st_mode & 0o7000))):
        raise ValueError(f'Unsafe file or directory: {path}')
    return info


def directory(path):
    if not path or '..' in Path(path).parts or any(ord(c) < 32 for c in str(path)):
        raise ValueError(f'Unsafe directory: {path!r}')
    path = Path(path).absolute()
    if sys.platform == 'darwin' and path.parts[1:2] in (('var',), ('tmp',)):
        path = Path('/private', *path.parts[1:])
    for parent in reversed(path.parents):
        inspect(parent, True)
    inspect(path, True)
    return path.resolve(strict=True)


def repository(root):
    # Bind discovery to the nearest visible worktree marker. In particular a
    # copied .git pointer must never redirect writes into a different repository.
    if any(key(p) == '.git' for p in root.parts):
        raise ValueError('Cannot scope Git administrative directories')
    ceilings = {Path(p).resolve() for p in os.environ.get('GIT_CEILING_DIRECTORIES', '').split(os.pathsep) if p}
    for top in (root, *root.parents):
        marker = top / '.git'
        if os.path.lexists(marker):
            break
        if top in ceilings:
            raise ValueError('No Git worktree within the discovery boundary')
    else:
        raise ValueError('Expected a Git worktree')
    linked = not stat.S_ISDIR(marker.lstat().st_mode)
    inspect(marker, not linked)
    actual, gitdir, prefix = git(root, 'rev-parse', '--show-toplevel', '--absolute-git-dir',
                                 '--show-prefix').splitlines()
    admin = directory(gitdir)
    if directory(actual) != top or top / prefix != root:
        raise ValueError('Unexpected Git working tree')
    if linked:
        backlink = admin / 'gitdir'
        inspect(backlink)
        if (admin.parent.name != 'worktrees' or top in admin.parents or
                Path(backlink.read_text(encoding='utf-8').rstrip('\r\n')) != marker):
            raise ValueError('Unverified linked worktree')
    elif admin != marker:
        raise ValueError('Unexpected Git directory')
    return admin


def original(root, name):
    path = root
    for part in name.split('/')[:-1]:
        path /= part
        try:
            inspect(path, True)
        except FileNotFoundError:
            return None
        if os.path.lexists(path / '.git'):
            raise ValueError(f'Nested repository: {name}')
    path = root / name
    try:
        inspect(path)
    except FileNotFoundError:
        return None
    return path


def snapshot(path, copy=None):
    if path is None:
        return None
    mode = stat.S_IMODE(inspect(path).st_mode)
    if copy is not None:
        copy.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, copy)
        copy.chmod(mode)
        path = copy
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return [digest.hexdigest(), mode]


def populate(root, work, names):
    ignored = git(root, 'check-ignore', '-z', '--stdin', data=('\0'.join(names) + '\0').encode(), codes=(0, 1))
    if ignored:
        raise ValueError(f'Ignored whitelist path: {ignored.split(chr(0))[0]}')
    files = set(names)
    for entry in git(root, 'ls-files', '--stage', '-z').split('\0')[:-1]:
        header, name = entry.split('\t', 1)
        if not header.startswith('100') or not header.endswith(' 0'):
            raise ValueError(f'Unsupported index entry: {name}')
        files.add(validate(name))
    for name in git(root, 'ls-files', '--others', '--exclude-standard', '-z').split('\0')[:-1]:
        if not (name.endswith(('/', '.pyc', '.pyo')) or GENERATED.intersection(key(name).split('/')[:-1])):
            files.add(validate(name))
    if len({key(n) for n in files}) != len(files):
        raise ValueError('Ambiguous file names')
    baseline = {}
    for name in sorted(files):
        source = original(root, name)
        if source is not None:
            baseline[name] = snapshot(source, work / name)
    return baseline


@contextmanager
def coordinator(root, create):
    store = repository(root) / 'caliper-scopes'
    if create:
        store.mkdir(mode=0o700, exist_ok=True)
    inspect(store, True)
    # Lock only coordinator operations. Workers never hold an open descriptor.
    lock = store / 'key'
    if os.path.lexists(lock):
        inspect(lock)
    flags = os.O_RDWR | getattr(os, 'O_BINARY', 0) | (os.O_CREAT if create else 0)
    with os.fdopen(os.open(lock, flags, 0o600), 'r+b') as stream:
        if os.name == 'nt':
            import msvcrt
            msvcrt.locking(stream.fileno(), msvcrt.LK_LOCK, 1)
        else:
            import fcntl
            fcntl.flock(stream, fcntl.LOCK_EX)
        secret = stream.read()
        if create and not secret and not any(store.glob('*.json')):
            secret = secrets.token_bytes(32)
            stream.write(secret)
            stream.flush()
        if len(secret) != 32:
            raise ValueError('Invalid scope key')
        # Stop Git discovery before it reaches the coordinator's index and refs.
        guard = store / '.git'
        if create and not os.path.lexists(guard):
            with guard.open('xb') as stream_guard:
                stream_guard.write(b'invalid git directory\n')
        inspect(guard)
        if guard.read_bytes() != b'invalid git directory\n':
            raise ValueError('Invalid scope boundary')
        yield store, secret


def manifest(path, secret):
    inspect(path)
    signature, data = path.read_bytes().split(b'\n', 1)
    if not hmac.compare_digest(signature, hmac.digest(secret, data, 'sha256').hex().encode()):
        raise ValueError('Invalid scope signature')
    record = json.loads(data)
    if path.stem != record['id']:
        raise ValueError('Mismatched scope ID')
    return record


def identity(path):
    info = inspect(path, True)
    # On Windows st_dev changed representation between Python 3.8 and 3.13.
    if not info.st_ino:
        raise ValueError('Filesystem lacks stable directory IDs')
    return [path.drive if os.name == 'nt' else info.st_dev, info.st_ino]


def remove_tree(folder):
    def retry_readonly(func, filename, error):
        if os.name != 'nt' or not isinstance(error[1], PermissionError):
            raise error[1]
        path = Path(filename)
        # Never chmod a link, including hard links to an original file.
        info = inspect(path)
        if info.st_mode & stat.S_IWRITE:
            raise error[1]
        path.chmod(stat.S_IWRITE)
        path.unlink()

    shutil.rmtree(folder, onerror=retry_readonly)


def prepare(root, store, secret, names):
    active = set()
    for path in store.glob('*.json'):
        record = manifest(path, secret)
        reserve(active, Path(record['cwd']), record['names'])
    reserve(active, root, names)
    work = store / secrets.token_hex(16)
    work.mkdir(mode=0o700)
    try:
        record = dict(id=work.name, cwd=str(root), origin=identity(root), work=identity(work),
                      names=names, baseline=populate(root, work, names))
        data = json.dumps(record, sort_keys=True).encode()
        with work.with_suffix('.json').open('xb') as stream:
            stream.write(hmac.digest(secret, data, 'sha256').hex().encode() + b'\n' + data)
    except BaseException:
        remove_tree(work)
        raise
    # Git Bash command substitution must not capture a trailing carriage return.
    sys.stdout.reconfigure(newline='\n')
    print(work)


def scan(work, folder, files, parents):
    for path in folder.iterdir():
        name = validate(path.relative_to(work).as_posix())
        if stat.S_ISDIR(path.lstat().st_mode):
            inspect(path, True)
            if name not in parents:
                raise ValueError(f'Outside whitelist: {name}/')
            scan(work, path, files, parents)
        else:
            files[name] = snapshot(path)


def review(root, work, record):
    before, names = record['baseline'], record['names']
    parents = {p.as_posix() for name in set(before).union(names) for p in Path(name).parents}
    after = {}
    scan(work, work, after, parents)
    changes = {n: after.get(n) for n in sorted(before.keys() | after.keys()) if before.get(n) != after.get(n)}
    for name in changes:
        if name not in names:
            raise ValueError(f'Outside whitelist: {name}')
    for name in names:
        if snapshot(original(root, name)) != before.get(name):
            raise ValueError(f'Original conflict: {name}')
    return changes


def install_missing(source, target):
    # Windows rename refuses an existing destination. POSIX rename would replace it.
    if os.name == 'nt':
        os.rename(source, target)
    else:
        os.link(source, target, follow_symlinks=False)
        source.unlink()


def rollback(stage, saved, written, created):
    retained = []
    for target, (moved, info, state) in reversed(written.items()):
        # Take the file back into its vacant staging slot before checking it.
        # An editor can replace the inode or write new bytes in place.
        try:
            os.replace(target, moved)
        except OSError as exc:
            if not isinstance(exc, FileNotFoundError):
                retained.append(target)
        else:
            try:
                if os.path.samestat(info, moved.lstat()) and snapshot(moved) == state:
                    continue
            except (OSError, ValueError):
                pass  # Treat an unverifiable file as a concurrent edit.
            try:
                install_missing(moved, target)
            except OSError:
                retained.append(moved)
        # Preserve a concurrent deletion too, even though the name is free.
        if target in saved:
            retained.append(saved.pop(target))
    for target, backup in reversed(saved.items()):
        try:
            install_missing(backup, target)
        except OSError:
            retained.append(backup)
    for folder in reversed(created):
        try:
            folder.rmdir()
        except OSError:
            pass  # A concurrent writer may now be using the directory.
    if retained:
        raise RuntimeError('Rollback incomplete. Recover files from: ' + ', '.join(map(str, retained)))
    remove_tree(stage)


def publish(root, work, before, changes):
    # Stage and verify every byte before moving the first original. Keep backups
    # until the last replacement succeeds, including for deletions.
    stage = Path(tempfile.mkdtemp(dir=work.parent, prefix='publish-'))
    saved, written, created = {}, {}, []
    try:
        for name, state in changes.items():
            if state and snapshot(work / name, stage / 'new' / name) != state:
                raise ValueError(f'Worker changed during apply: {name}')
        for name, state in changes.items():
            target = root / name
            if snapshot(original(root, name)) != before.get(name):
                raise ValueError(f'Original conflict: {name}')
            if name in before:
                backup = stage / 'old' / name
                backup.parent.mkdir(parents=True, exist_ok=True)
                os.replace(target, backup)
                saved[target] = backup
                if snapshot(backup) != before[name]:
                    raise ValueError(f'Original conflict: {name}')
            if state:
                for parent in reversed(target.relative_to(root).parents):
                    folder = root / parent
                    if not folder.exists():
                        folder.mkdir()
                        created.append(folder)
                staged = stage / 'new' / name
                info = inspect(staged)
                install_missing(staged, target)
                written[target] = (staged, info, state)
        # A writer holding the original open can still update its moved inode
        # while later edits are being installed. Roll back before deleting it.
        for target, backup in saved.items():
            name = target.relative_to(root).as_posix()
            if snapshot(backup) != before[name]:
                raise ValueError(f'Original conflict: {name}')
    except BaseException:
        rollback(stage, saved, written, created)
        raise
    remove_tree(stage)


def finish(root, store, secret, command, scope):
    work = Path(scope)
    if not work.is_absolute() or work.parent != store or not re.fullmatch('[0-9a-f]{32}', work.name):
        raise ValueError('Expected an absolute scope path from prepare')
    receipt = work.with_suffix('.json')
    record = manifest(receipt, secret)
    if (Path(record['cwd']) != root or record['origin'] != identity(root) or
            record['work'] != identity(work)):
        raise ValueError('Scope does not belong to this working directory')
    if command != 'discard':
        changes = review(root, work, record)
        if command == 'check':
            print(json.dumps(list(changes)))
            return
        publish(root, work, record['baseline'], changes)
    remove_tree(work)
    receipt.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    commands = parser.add_subparsers(dest='command', required=True)
    for command in ('prepare', 'check', 'apply', 'discard'):
        sub = commands.add_parser(command, allow_abbrev=False)
        sub.add_argument('--cwd', required=True)
        sub.add_argument('--whitelist' if command == 'prepare' else '--scope', required=True)
    args = parser.parse_args()
    try:
        root = directory(args.cwd)
        with coordinator(root, args.command == 'prepare') as (store, secret):
            if args.command == 'prepare':
                prepare(root, store, secret, grants(args.whitelist))
            else:
                finish(root, store, secret, args.command, args.scope)
    except (OSError, ValueError, RuntimeError) as exc:
        parser.error(str(exc))


if __name__ == '__main__':
    main()
