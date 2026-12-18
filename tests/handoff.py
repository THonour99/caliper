"""Compare actual handoff summaries with Git porcelain at the display limit."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = os.name == 'nt'

with tempfile.TemporaryDirectory(dir=ROOT, prefix='.handoff-') as temp:
    work = Path(temp)
    repo = work / 'repo with spaces'
    repo.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith(('GIT_', 'HC_'))}
    env.update(GIT_CEILING_DIRECTORIES=str(work), GIT_CONFIG_GLOBAL=os.devnull)
    import json
    entry = dict(name='worker', state='live', status='working', parent='t1')
    panes = [dict(entry, address=addr, cwd=(folder / '.git/caliper-scopes' / ('a' * 32)).as_posix())
             for addr, folder in [('t9', repo), ('t8', work)]]
    panes.append(dict(entry, address='t7', parent='other-project'))  # No cwd to establish ownership.
    (work / 'panes.json').write_text(json.dumps({'terminals': panes}), encoding='utf-8')
    (work / 'hc').write_bytes(b'#!/bin/sh\ncat "$(dirname "$0")/panes.json"\n')
    (work / 'hc').chmod(0o755)
    (work / 'hc.cmd').write_bytes(b'@type "%~dp0panes.json"\r\n')
    env['PATH'] = str(work) + os.pathsep + env['PATH']
    bash = shutil.which('bash')
    if WINDOWS:
        cygpath = Path(shutil.which('cygpath') or Path(shutil.which('git')).parents[1] / 'usr/bin/cygpath.exe')
        bash = str(cygpath.with_name('bash.exe'))
    out = work / 'snapshot.md'
    commands = [[bash, 'scripts/hc-handoff.sh', '--objective', 'test', '--next', 'verify',
                 '--cwd', str(repo), '--out', str(out)]]
    if WINDOWS:
        commands.append(['powershell.exe', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass',
                         '-File', 'scripts/hc-handoff.ps1', '-Objective', 'test', '-NextAction', 'verify',
                         '-Cwd', str(repo), '-OutFile', str(out)])

    def git(*args):
        return subprocess.check_output(['git', '-C', str(repo), *args], env=env, text=True)

    git('init', '-q')
    git('-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', 'commit', '--allow-empty', '-qm', 'base')
    for count in (0, 15, 16, 38):
        for i in range(count):
            (repo / f'item {i:02};name.txt').touch()
        rows = git('status', '--short').splitlines()
        assert len(rows) == count
        expected = '; '.join(rows[:15]) or 'clean'
        if count > 15:
            expected += f' (+{count - 15} more)'
        for cmd in commands:
            subprocess.run(cmd, cwd=ROOT, env=env, check=True, stdout=subprocess.PIPE, timeout=30)
            lines = out.read_text(encoding='utf-8-sig').splitlines()
            assert lines[6] == '- Active hc Child Panes: t9(worker:working)', (cmd[0], lines[6])
            actual = lines[2]
            assert actual == '- Working Tree: ' + expected, (cmd[0], count, actual)
            out.unlink()
    env['HC_TERMINAL_ID'] = 'other-project'
    for cmd in commands:
        subprocess.run(cmd, cwd=ROOT, env=env, check=True, stdout=subprocess.PIPE, timeout=30)
        assert out.read_text(encoding='utf-8-sig').splitlines()[6] == '- Active hc Child Panes: t7(worker:working)'
        out.unlink()
    print('PASS handoff', len(commands), 'shells, 0/15/16/38 changes and pane ownership')
