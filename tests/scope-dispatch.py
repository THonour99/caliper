"""Exercise in-place and explicitly isolated work through the real spawn wrappers."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = os.name == 'nt'


def fake(args):
    with open(Path.cwd().parent / 'calls', 'a', encoding='utf-8') as log:
        print(args[0], file=log)
    assert args[:4] == ['run', '--bg', '--json', '--name'] and '--timeout' not in args
    cwd = Path(args[args.index('--cwd') + 1])
    labels = [args[i + 1] for i, arg in enumerate(args) if arg == '--label']
    assert 'caliper.role=impl' in labels and 'edit' in args[-1]
    assert ('source file' in args[-1]) == ('caliper.whitelist=source file' in labels)
    assert (cwd / 'source file').read_bytes() == b'local change'
    (cwd / 'source file').write_bytes(b'worker change')
    print(json.dumps(dict(address='t23', state='live', cwd=str(cwd), labels=labels,
                          status={'state': 'working'}, first_message=dict(sent=True, started=True))))


def exercise(base, ps):
    repo, tools = base / 'sample repo', base / 'tools'
    repo.mkdir()
    tools.mkdir()
    env = {k: v for k, v in os.environ.items() if k.upper() in
           ('SYSTEMROOT', 'WINDIR', 'COMSPEC', 'PATHEXT', 'SYSTEMDRIVE', 'OS')}
    env.update(APPDATA=str(base), LOCALAPPDATA=str(base), GIT_CONFIG_NOSYSTEM='1', PYTHONDONTWRITEBYTECODE='1')
    env.update(HOME=str(base), USERPROFILE=str(base), TMPDIR=str(base), TEMP=str(base), TMP=str(base),
               TEST_PYTHON=sys.executable, TEST_DRIVER=str(Path(__file__).resolve()),
               GIT_CONFIG_GLOBAL=os.devnull, GIT_CEILING_DIRECTORIES=str(base), HC_SESSION='scope-test')
    paths = [tools, Path(shutil.which('git')).parent, Path(sys.executable).parent]
    if WINDOWS:
        paths.append(Path(env['SYSTEMROOT']) / 'System32')
    else:
        paths.extend(['/usr/bin', '/bin'])
    if ps:
        (tools / 'hc.cmd').write_bytes(b'@"%TEST_PYTHON%" -B "%TEST_DRIVER%" fake %*\r\n')
        prefix = ['powershell.exe', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File',
                  str(ROOT / 'scripts/hc-spawn.ps1')]
        task = ['-Name', 'fix', '-Cwd', str(repo), '-Template', 'codex-impl', '-Prompt', 'edit']
        isolate, whitelist = ['-Isolate'], ['-Whitelist', 'source file']
    else:
        bash = shutil.which('bash')
        if WINDOWS:
            cygpath = Path(shutil.which('cygpath') or Path(shutil.which('git')).parents[1] / 'usr/bin/cygpath.exe')
            bash = str(cygpath.with_name('bash.exe'))
            paths.insert(1, cygpath.parent)
        (tools / 'hc').write_bytes(b'#!/bin/sh\nexec "$TEST_PYTHON" -B "$TEST_DRIVER" fake "$@"\n')
        (tools / 'hc').chmod(0o755)
        prefix = [bash, str(ROOT / 'scripts/hc-spawn.sh')]
        task = ['fix', str(repo), 'codex-impl', 'edit']
        isolate, whitelist = ['--isolate'], ['--whitelist', 'source file']
    env['PATH'] = os.pathsep.join(map(str, paths))
    source = repo / 'source file'
    calls = base / 'calls'

    def launch(options, expected=0):
        calls.write_text('')
        source.write_bytes(b'local change')
        result = subprocess.run(prefix + options + task, cwd=repo, env=env, capture_output=True, timeout=30)
        assert result.returncode == expected, (result.returncode, result.stdout, result.stderr)
        assert calls.read_text().splitlines() == ([] if expected else ['run'])
        if expected:
            assert source.read_bytes() == b'local change' and not result.stdout
            return
        data = json.loads(result.stdout)
        assert ('caliper.whitelist=source file' in data['labels']) == (whitelist[0] in options)
        assert (b'CALIPER_SCOPE=' in result.stderr) == (isolate[0] in options)
        return Path(data['cwd'])

    # Neither the ordinary template nor the high tier implicitly requires Git or a copy.
    assert launch([]).resolve() == repo.resolve() and source.read_bytes() == b'worker change'
    launch(isolate, 2)
    launch(isolate + whitelist, 2)  # Non-Git: never fall back to writing the original.
    subprocess.run(['git', 'init', '-q'], cwd=repo, env=env, check=True)
    task[task.index('codex-impl')] = 'codex-impl-high'
    for options in ([], whitelist):
        assert launch(options).resolve() == repo.resolve() and source.read_bytes() == b'worker change'
        assert not (repo / '.git/caliper-scopes').exists()
    scope = launch(isolate + whitelist)
    assert scope.resolve() != repo.resolve() and source.read_bytes() == b'local change'
    subprocess.run([sys.executable, str(ROOT / 'scripts/hc-scope.py'), 'apply', '--cwd', str(repo),
                    '--scope', str(scope)], cwd=repo, env=env, check=True, timeout=30)
    assert source.read_bytes() == b'worker change' and not scope.exists()
    print('PASS direct, optional file scope, explicit isolation', 'PowerShell' if ps else 'Bash')


if __name__ == '__main__':
    if sys.argv[1:] and sys.argv[1] == 'fake':
        fake(sys.argv[2:])
    else:
        for ps in ([False, True] if WINDOWS else [False]):
            with tempfile.TemporaryDirectory(prefix='scope-dispatch-') as folder:
                exercise(Path(folder), ps)
