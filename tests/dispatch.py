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
    queue = replies.get(args[0], [])
    if not queue:
        sys.exit(98)
    reply = queue.pop(0)
    Path('replies').write_text(json.dumps(replies))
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
                           ('python3', 'exit 9009'), ('python', 'exec "$TEST_PYTHON" -B "$@"'),
                           ('sleep', 'exit 97')]:
            (tools / name).write_bytes(('#!/bin/sh\n' + body + '\n').encode())
            (tools / name).chmod(0o755)

    count = 0
    failures = []

    def check(name, rc, *, run=None, get=(), send=None, keys=(), wait=False, guide=False, text='hello', template='codex-search', expected_ops=None):
        nonlocal count
        count += 1
        spawn = run is not None
        script = 'hc-' + ('spawn' if spawn else 'send') + ('.ps1' if ps else '.sh')
        if spawn:
            args = (['-Name', 'worker', '-Cwd', str(work), '-Template', template, '-Prompt', text, '-EnterDelayMs', '0']
                    if ps else ['worker', str(work), template, text])
        else:
            args = (['-Wait' if ps else '--wait'] if wait else [])
            if guide:
                args.append('-Guide' if ps else '--guide')
            args += ['-Target', 'worker', '-Message', text] if ps else ['worker', text]
        replies = dict(run=[run], get=list(get), send=[send], keys=list(keys))
        (work / 'replies').write_text(json.dumps(replies))
        (work / 'calls').write_text('')
        result = subprocess.run(shell + [str(ROOT / 'scripts' / script)] + args, cwd=work, env=env,
                                capture_output=True, stdin=subprocess.DEVNULL, timeout=20)
        calls = [json.loads(s) for s in (work / 'calls').read_text().splitlines()]
        ops = [c[0] for c in calls]
        try:
            assert result.returncode == rc, (result.returncode, rc)
            if expected_ops is not None:
                expected = expected_ops
            else:
                expected = ['run'] if spawn else ['get'] * len(get) + ['send'] * int(send is not None)
            assert ops == expected, (ops, expected)
            if name == 'busy':
                assert b'BUSY' in result.stderr
            if send is not None:
                cmd = calls[-1]
                assert cmd[-2] == ('t99' if get else 'worker') and ('--wait' in cmd) == wait
                assert '--force' not in cmd and '--timeout' not in cmd and '--json' in cmd
                if guide:
                    assert cmd[cmd.index('--if') + 1] == 'working'
                elif get[0]['status'] == pane()['status']:
                    assert cmd[cmd.index('--if') + 1] == 'idle'
                else:
                    assert '--if' not in cmd
                if wait and isinstance(send, dict) and send.get('wait'):
                    assert json.loads(result.stdout) == send['wait']
            if rc == 0:
                data = json.loads(result.stdout)
                if spawn:
                    assert '--bg' in calls[0] and 'codex-search' in calls[0]
                    labels = [calls[0][i + 1] for i, arg in enumerate(calls[0]) if arg == '--label']
                    assert 'caliper.role=search' in labels and 'caliper.tier=low' in labels
                elif not wait:
                    assert data == send
                if len(text) > 300:
                    brief, = [p for p in (work / 'hc-spawn-briefs').glob('*.md') if p.name in calls[-1][-1]]
                    assert brief.read_text(encoding='utf-8') == text
                    assert brief.name in (calls[0] if spawn else cmd)[-1]
                    if spawn:
                        assert any(v.startswith('caliper.brief=') and v.endswith(brief.name) for v in labels)
            return calls
        except AssertionError as err:
            failures.append(name)
            print(script, name, err, ops, result.stderr[:180], flush=True)
            return []

    first = {'sent': True, 'started': True, 'turn': 4}
    pending = dict(first, started=False)
    delivered = {'turn': 4, 'status': 'idle', 'started': True}
    late = dict(delivered, started=False)
    completed = {'terminal': 't99', 'ended': True, 'reason': 'status', 'turn': 5, 'status': 'done', 'children': []}
    check('native-run', 0, run=json.dumps(pane(first_message=first), indent=2), text='a' * 320)
    check('native-send', 0, get=[pane()], send=delivered, text='b' * 320)
    check('native-wait', 0, get=[pane('done')], send=dict(delivered, status='done', wait=completed), wait=True)
    check('native-run-failure', 7, run=7)
    check('native-send-failure', 3, get=[pane()], send=3)
    check('native-get-failure', 3, get=[3])
    check('bad-json', 10, run='{"address":"t99","first_message":{"sent":true,"started":true}')
    check('invalid-receipt', 10, run=pane(first_message=dict(first, sent='true')))
    check('missing-turn', 0, run=dict(address='t99', state='live', first_message={'sent': True}))
    check('no-json', 10, run='t99')
    check('missing-address', 10, run={'state': 'live', 'status': 'working'})
    check('busy', 10, get=[pane('working')])
    check('remote-brief', 10, get=[pane(address='remote/t99')], text='x' * 320)
    check('guide', 0, guide=True, send=dict(delivered, status='working'))
    check('guide-same-turn', 0, guide=True, send=dict(late, status='working'))
    check('guide-long', 0, guide=True, get=[pane('working')], send=dict(late, status='working'), text='g' * 320)
    check('guide-remote', 10, guide=True, get=[pane('working', address='remote/t99')], text='g' * 320)
    check('guide-idle', 10, guide=True, send=10)
    check('guide-blocked', 9, guide=True, send=9)
    check('guide-wait', 2, guide=True, wait=True)
    check('guide-bad', 10, guide=True, send='not json')
    check('guide-unsent', 10, guide=True, send=dict(late, sent=False))
    check('stale-working', 10, get=[pane()], send=dict(late, status='working'))
    check('old-turn', 10, get=[pane()], send=dict(late, status='done', turn=5))
    check('timeout', 10, get=[pane()], wait=True, send={'turn': 4, 'status': 'idle', 'started': True,
          'wait': {'ended': False, 'reason': 'timeout', 'status': 'working', 'turn': 4}})
    check('no-receipt', 10, run=pane(records={'other': {'state': 'working'}}))
    check('exited-launch', 10, run=pane('working', first_message=first, exit_code=1))
    check('unsent', 9, run=pane('working', first_message=dict(first, sent=False)))
    check('unconfirmed-launch-non-codex', 10, run=pane(first_message=pending), template='claude-review')
    check('codex-enter-recovery', 0, run=pane(first_message=pending),
          get=[pane('idle', 4), pane('working', 4)], keys=[{}],
          expected_ops=['run', 'get', 'keys', 'get'])
    check('codex-enter-still-stuck', 10, run=pane(first_message=pending),
          get=[pane('idle', 4)] * 6, keys=[{}] * 3,
          expected_ops=['run', 'get', 'keys', 'get', 'get', 'keys', 'get', 'get', 'keys', 'get'])
    check('old-launch', 10, run=pane('done', first_message=pending))
    check('unconfirmed-send', 10, get=[pane()], send=late)
    check('no-counter-needed', 0, get=[pane()], send={'started': True, 'status': 'idle'})
    check('bad-send', 10, get=[pane()], send='not json')
    check('wrong-type', 10, get=[pane()], send=dict(delivered, started='true'))
    check('no-wait', 10, get=[pane()], send=delivered, wait=True)
    check('not-started', 10, get=[pane()], send=dict(late, wait=dict(completed, reason='not_started')), wait=True)
    check('interrupt', 10, get=[pane()], send=dict(delivered, wait=dict(completed, reason='message')), wait=True)
    check('native-completion', 0, get=[pane()], send=dict(delivered, wait=dict(completed, turn=4)), wait=True)
    for status, rc in [('blocked', 9), ('error', 10), ('finished', 11)]:
        failed = pane(status, 5) if status != 'finished' else pane('done', 5, state='finished')
        check('launch-' + status, rc, run=dict(failed, first_message=first))
        check('pre-' + status, rc, get=[failed])
        check('post-' + status, rc, get=[pane()], send=dict(failed, started=False))
        final = dict(completed, status=status) if status != 'finished' else dict(completed, reason='exit')
        check('wait-' + status, rc, get=[pane()], send=dict(delivered, wait=final), wait=True)
    print('PowerShell' if ps else 'Bash', count, 'cases,', len(failures), 'failed', flush=True)
    return failures


if __name__ == '__main__':
    if sys.argv[1:] and sys.argv[1] == 'fake':
        fake_hc(sys.argv[2:])
    else:
        failed = []
        for powershell in ([False, True] if WINDOWS else [False]):
            with tempfile.TemporaryDirectory(dir=ROOT, prefix='.dispatch-') as folder:
                failed.extend(exercise(Path(folder), powershell))
        sys.exit(bool(failed))
