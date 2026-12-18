"""Exercise both dispatch helpers against a scripted hc, never a running core."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = os.name == 'nt'


def fake_hc(args):
    with open('calls', 'a', encoding='utf-8') as log:
        print(json.dumps(args), file=log)
    replies = json.loads(Path('replies').read_text())
    if args[0] not in replies:
        sys.exit(98)
    reply = replies[args[0]]
    if isinstance(reply, int):
        print('{"error":{"kind":"failed"}}', file=sys.stderr)
        sys.exit(reply)
    print(reply if isinstance(reply, str) else json.dumps(reply, separators=(',', ':')))


def pane(status='idle', turn=4, **extra):
    return dict({'state': 'live', 'address': 't99', 'status': {'app': 'codex', 'state': status},
                 'turn': turn}, **extra)


def exercise(work, ps):
    tools = work / 'bin'
    tools.mkdir()
    env = {k: v for k, v in os.environ.items() if k.upper() in
           ('SYSTEMROOT', 'WINDIR', 'COMSPEC', 'PATHEXT', 'SYSTEMDRIVE', 'OS')}
    env.update(HOME=str(work), USERPROFILE=str(work), TEMP=str(work), TMP=str(work), TMPDIR=str(work),
               APPDATA=str(work), LOCALAPPDATA=str(work), HC_SESSION='fake-dispatch',
               PYTHONDONTWRITEBYTECODE='1', GIT_CEILING_DIRECTORIES=str(work.parent))
    env['TEST_PYTHON'] = sys.executable
    env['TEST_DRIVER'] = str(Path(__file__).resolve())
    if ps:
        shell = [shutil.which('powershell.exe'), '-NoProfile', '-NonInteractive', '-ExecutionPolicy',
                 'Bypass', '-File']
        env['PATH'] = str(tools) + ';' + env['SYSTEMROOT'] + r'\System32'
        (tools / 'hc.cmd').write_bytes(b'@"%TEST_PYTHON%" -B "%TEST_DRIVER%" fake %*\r\n')
        # Check cold shell startup and fixture resolution separately. The dispatch
        # deadline below still applies to every real script invocation.
        probe = r'''
$ErrorActionPreference = 'Stop'
$PSModuleAutoLoadingPreference = 'None'
[Console]::WriteLine('Shell ready at ' + [DateTime]::UtcNow.ToString('o'))
$hc = Get-Command hc -CommandType Application
if ($hc.Source -ne [IO.Path]::Combine($env:HOME, 'bin\hc.cmd')) { throw 'Unexpected hc' }
[Console]::WriteLine('Fixture ready at ' + [DateTime]::UtcNow.ToString('o'))
$null = Get-Command git -CommandType Application -ErrorAction SilentlyContinue
[Console]::WriteLine('Git probe done at ' + [DateTime]::UtcNow.ToString('o'))
exit 0
'''
        print('Starting PowerShell fixture', flush=True)
        subprocess.run(shell[:-1] + ['-Command', probe], cwd=work, env=env, check=True,
                       stdin=subprocess.DEVNULL, timeout=90)
    else:
        bash = shutil.which('bash')
        if WINDOWS:
            cygpath = Path(shutil.which('cygpath') or Path(shutil.which('git')).parents[1] / 'usr/bin/cygpath.exe')
            bash = str(cygpath.with_name('bash.exe'))
            env['PATH'] = str(tools) + ';' + str(cygpath.parent)
        else:
            env['PATH'] = str(tools) + ':/usr/bin:/bin'
        shell = [bash, '--noprofile', '--norc']
        for name, body in [('hc', 'exec "$TEST_PYTHON" -B "$TEST_DRIVER" fake "$@"'),
                           ('python3', 'exit 9'), ('python', 'exec "$TEST_PYTHON" -B "$@"'),
                           ('sleep', 'exit 97')]:
            (tools / name).write_bytes(('#!/bin/sh\n' + body + '\n').encode())
            (tools / name).chmod(0o755)

    count = 0
    failures = []

    def check(name, rc, *, run=None, get=None, send=None, wait=False, guide=False, text='hello',
              template='codex-search', target='worker', inline=False, hint=None):
        nonlocal count
        count += 1
        spawn = run is not None
        script = 'hc-' + ('spawn' if spawn else 'send') + ('.ps1' if ps else '.sh')
        args = ['-EnterDelayMs', '60000'] if ps else []
        if inline:
            args.append('-NoSpill' if ps else '--no-spill')
        if spawn:
            args += (['-Name', 'worker', '-Cwd', str(work), '-Template', template, '-Prompt', text]
                     if ps else ['worker', str(work), template, text])
        else:
            if wait:
                args.append('-Wait' if ps else '--wait')
            if guide:
                args.append('-Guide' if ps else '--guide')
            args += ['-Target', target, '-Message', text] if ps else [target, text]
        if not spawn and not guide and get is None:
            get = pane()
        replies = {op: reply for op, reply in [('run', run), ('get', get), ('send', send)] if reply is not None}
        (work / 'replies').write_text(json.dumps(replies))
        (work / 'calls').write_text('')
        try:
            result = subprocess.run(shell + [str(ROOT / 'scripts' / script)] + args, cwd=work, env=env,
                                    capture_output=True, stdin=subprocess.DEVNULL, timeout=20)
        except subprocess.TimeoutExpired:
            print(script, name, 'brief created:', any((work / 'hc-spawn-briefs').glob('*.md')),
                  'hc called:', bool((work / 'calls').stat().st_size), flush=True)
            raise
        calls = [json.loads(s) for s in (work / 'calls').read_text().splitlines()]
        ops = [c[0] for c in calls]
        try:
            assert result.returncode == rc, (result.returncode, rc)
            assert ops == list(replies), (ops, list(replies))
            if name in ('busy', 'busy-wait'):
                assert b'BUSY' in result.stderr
            if hint:
                assert ('hc read ' + hint).encode() in result.stderr
            if get is not None:
                assert calls[0] == ['get', target, '--json']
            if spawn:
                cmd = calls[0]
                assert cmd[:4] == ['run', '--bg', '--json', '--name'] and cmd[-2] == template
                assert '--timeout' not in cmd
                if isinstance(run, dict):
                    assert json.loads(result.stdout) == run
            if send is not None:
                cmd = calls[-1]
                flags = ['--if', 'working'] if guide else []
                if not guide and get['status']['state'] == 'idle':
                    flags += ['--if', 'idle']
                if wait:
                    flags.append('--wait')
                assert cmd[:-1] == ['send', '--json', *flags, get['address'] if get else target], cmd
                if wait and isinstance(send, dict) and send.get('wait'):
                    assert json.loads(result.stdout) == send['wait']
            if rc == 0:
                data = json.loads(result.stdout)
                if spawn:
                    labels = [cmd[i + 1] for i, arg in enumerate(cmd) if arg == '--label']
                    role, tier = ('verify', 'medium') if template == 'codex-verify' else ('search', 'low')
                    assert 'caliper.role=' + role in labels and 'caliper.tier=' + tier in labels
                elif not wait:
                    assert data == send
                if not inline and (len(text) > 300 or '\n' in text):
                    brief, = [p for p in (work / 'hc-spawn-briefs').glob('*.md') if p.name in cmd[-1]]
                    assert brief.read_text(encoding='utf-8') == text
                    if spawn:
                        assert any(v.startswith('caliper.brief=') and v.endswith(brief.name) for v in labels)
                else:
                    assert cmd[-1] == text
        except AssertionError as err:
            failures.append(name)
            print(script, name, err, ops, result.stderr[:180], flush=True)

    first = {'sent': True, 'started': True, 'turn': 4}
    pending = dict(first, started=False)
    delivered = {'turn': 4, 'status': 'idle', 'started': True}
    late = dict(delivered, started=False)
    completed = {'terminal': 't99', 'ended': True, 'reason': 'status', 'turn': 5, 'status': 'done', 'children': []}
    check('native-run', 0, run=json.dumps(pane(first_message=first), indent=2), text='a' * 320)
    check('verify', 0, run=pane(first_message=first), template='codex-verify')
    check('native-send', 0, send=delivered)
    check('local-brief', 0, get=pane(), send=delivered, text='b' * 320)
    check('native-wait', 0, send=dict(delivered, status='done', wait=completed), wait=True)
    check('busy', 10, get=pane('working'))
    check('busy-wait', 10, get=pane('working'), wait=True)
    check('idle-race', 10, get=pane(), send=10)
    check('brief-wait', 0, get=pane('done'), send=dict(delivered, wait=completed), wait=True, text='line one\nline two')
    check('remote-inline', 0, target='remote/t99', get=pane(address='remote/t99'), send=delivered, text='x' * 320, inline=True)
    check('native-run-failure', 7, run=7)
    check('native-send-failure', 3, send=3)
    check('native-get-failure', 3, get=3, text='x' * 320)
    check('bad-json', 10, run='{"address":"t99","first_message":{"sent":true,"started":true}')
    check('invalid-receipt', 10, run=pane(first_message=dict(first, sent='true')))
    check('missing-turn', 0, run=dict(address='t99', state='live', first_message={'sent': True}))
    check('no-json', 10, run='t99')
    check('missing-address', 10, run={'state': 'live', 'status': 'working'})
    check('remote-brief', 10, get=pane(address='remote/t99'), text='x' * 320)
    check('guide', 0, guide=True, send=dict(delivered, status='working'))
    check('guide-same-turn', 0, guide=True, send=dict(late, status='working'))
    check('guide-long', 0, guide=True, get=pane('working'), send=dict(late, status='working'), text='g' * 320)
    check('guide-remote', 10, guide=True, get=pane('working', address='remote/t99'), text='g' * 320)
    check('guide-idle', 10, guide=True, send=10)
    check('guide-blocked', 9, guide=True, send=9)
    check('guide-wait', 2, guide=True, wait=True)
    check('guide-bad', 10, guide=True, send='not json')
    check('guide-unsent', 10, guide=True, send=dict(late, sent=False))
    check('stale-working', 10, send=dict(late, status='working'))
    check('old-turn', 10, send=dict(late, status='done', turn=5))
    check('timeout', 10, wait=True, send=dict(delivered, wait={'ended': False, 'reason': 'timeout', 'status': 'working'}))
    check('no-receipt', 10, run=pane(records={'other': {'state': 'working'}}))
    check('exited-launch', 10, run=pane('working', first_message=first, exit_code=1))
    check('unsent', 9, run=pane('working', first_message=dict(first, sent=False)), hint='t99')
    check('unconfirmed-launch-non-codex', 10, run=pane(first_message=pending), template='claude-review')
    check('codex-unconfirmed', 10, run=pane(first_message=pending), hint='t99')
    check('old-launch', 10, run=pane('done', first_message=pending))
    check('unconfirmed-send', 10, send=late, hint='t99')
    check('no-counter-needed', 0, send={'started': True, 'status': 'idle'})
    check('bad-send', 10, send='not json')
    check('wrong-type', 10, send=dict(delivered, started='true'))
    check('no-wait', 10, send=delivered, wait=True)
    check('not-started', 10, send=dict(late, wait=dict(completed, reason='not_started')), wait=True, hint='t99')
    check('interrupt', 10, send=dict(delivered, wait=dict(completed, reason='message')), wait=True)
    check('native-completion', 0, send=dict(delivered, wait=dict(completed, turn=4)), wait=True)
    for status, rc in [('blocked', 9), ('error', 10), ('finished', 11)]:
        failed = pane(status, 5) if status != 'finished' else pane('done', 5, state='finished')
        check('launch-' + status, rc, run=dict(failed, first_message=first))
        check('pre-' + status, rc, get=failed, text='x' * 320)
        check('post-' + status, rc, send=dict(failed, started=False))
        final = dict(completed, status=status) if status != 'finished' else dict(completed, reason='exit')
        check('wait-' + status, rc, send=dict(delivered, wait=final), wait=True)
    print('PowerShell' if ps else 'Bash', count, 'cases,', len(failures), 'failed', flush=True)
    return failures


if __name__ == '__main__':
    if sys.argv[1:] and sys.argv[1] == 'fake':
        fake_hc(sys.argv[2:])
    else:
        failed = []
        for powershell in ([False, True] if WINDOWS else [False]):
            with tempfile.TemporaryDirectory(prefix='dispatch-') as folder:
                failed.extend(exercise(Path(folder), powershell))
        sys.exit(bool(failed))
