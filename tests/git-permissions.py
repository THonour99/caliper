"""Check the effective opt-in Git rules emitted by both installer backends."""
import json
from pathlib import Path
import re
import runpy
import shutil
import sys

fixture = runpy.run_path(str(Path(__file__).with_name('install-rollback.py')))
old = r'''^git(\s+-C\s+(\S+|"[^"]+"|'[^']+'))?\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\s+list)(\s+[^;&|]+)?$'''


def verify():
    tools = case.kit.parent / 'bin'
    if node:
        case.env['TEST_NODE'] = shutil.which('node')
        if ps:
            (tools / 'node.cmd').write_bytes(b'@"%TEST_NODE%" %*\r\n')
        else:
            (tools / 'node').write_bytes(b'#!/bin/sh\nexec "$TEST_NODE" "$@"\n')
            (tools / 'node').chmod(0o755)
    settings = case.agy / 'settings.json'
    settings.parent.mkdir(parents=True)
    personal = 'command(git log -2)'
    old_hc = r'''^hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events)(\s+.*)?$'''
    old_wrap = (
        r'''^((&\s*)?|pwsh(\s+-NoProfile)?\s+-File\s+)["']?([^"'\s]*[\\/])?(hc-spawn|hc-send|hc-handoff)\.ps1["']?(\s+[^;&|]+)?$'''
        if ps else
        r'''^(bash\s+)?["']?([^"'\s]*/)?(hc-spawn|hc-send|hc-handoff)\.sh["']?(\s+[^;&|]+)?$'''
    )
    # The Python backend escaped double quotes differently in its persisted rule.
    legacy = [f'{kind}(regex:{pattern})' for kind in ('command', 'unsandboxed')
              for pattern in (old, old.replace('"', r'\"'), old_hc, old_wrap, old_wrap.replace('"', r'\"'))]
    settings.write_text(json.dumps({'permissions': {'allow': [personal] + legacy}}), encoding='utf-8')
    case.skill.mkdir(parents=True)
    prefs = case.skill / '.kit-config'
    prefs.write_bytes(b'PROFILE=gemini-gpt\nSETUP_AGY_ALLOW_HC=1\n')
    del case.env['CALIPER_AGY_ALLOW_HC']
    case.env['CALIPER_PROFILE'] = 'gpt-only'
    before = settings.read_bytes()
    assert 'Legacy Git permissions' in case.install(False)
    assert settings.read_bytes() == before and not settings.with_suffix('.json.bak').exists()
    assert 'SETUP_AGY_ALLOW_HC=1' in prefs.read_text().splitlines()
    case.env['CALIPER_PROFILE'] = 'gemini-gpt'
    case.install(False)
    config = json.loads(settings.read_text(encoding='utf-8'))
    assert config['title']['command'].startswith('node ' if node else 'python'), config['title']
    allow = config['permissions']['allow']
    assert allow.count(personal) == 1 and not set(legacy).intersection(allow), allow
    assert not any(r.startswith('unsandboxed(regex:^git') for r in allow), allow
    queries = [r[len('command(regex:'):-1] for r in allow if r.startswith('command(regex:^git')]
    assert len(queries) == 1 and len(set(allow)) == len(allow) == 4, allow
    hc_rules = [r for r in allow if '^hc ' in r]
    assert len(hc_rules) == 2 and all('|put|keep|' in r for r in hc_rules), hc_rules
    assert not any('hc-spawn' in r for r in allow), allow
    assert [r for r in allow if 'git' in r.lower()] == [personal, f'command(regex:{queries[0]})']
    expected = (
        '^git( -C [A-Za-z0-9_./:~@][A-Za-z0-9_./:~@-]*)? '
        '(status( (--short|-s|-sb|--porcelain|--branch))*'
        '|diff( (--stat|--name-only|--name-status|--cached|--staged|--no-color|-U[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*'
        '|log( (--oneline|--decorate|--stat|--graph|--no-merges|-n [0-9]+|-[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*'
        '|show( (--stat|--name-only|--name-status|--oneline|--no-patch|-s|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*'
        '|blame( (-L [0-9,+-]+|--line-porcelain|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*'
        '|rev-parse( (--short|--abbrev-ref|--show-toplevel|--git-dir|--absolute-git-dir|--is-inside-work-tree|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*'
        '|branch( (--show-current|--list|-a|--all|-v|-vv))*'
        '|tag( (--list|-l))*'
        '|ls-files( (-s|--stage|-m|-o|--exclude-standard|--|[A-Za-z0-9_./*?][A-Za-z0-9_./*?@-]*))*'
        '|worktree list( --porcelain)?)$'
    )
    assert queries[0] == expected, queries[0]
    check = re.compile(queries[0]).search
    for args in ('status', 'status -s', 'status --short', 'diff --stat', 'diff -- src/a.c', 'diff HEAD~1..HEAD',
                 'log -n 5 --oneline --decorate', 'show --stat HEAD', 'blame -L 1,20 README.md',
                 '-C repo status --short', 'branch --show-current', 'branch --list', 'tag --list',
                 'ls-files -s install.sh', 'worktree list'):
        assert check('git ' + args), args
    for args in ('branch new', 'branch -D topic', 'branch -m new', 'tag v1', 'tag -d v1',
                 'log --output=file', 'diff --ext-diff', 'status; echo x', 'status\nwhoami',
                 'status > out', '-C repo tag test', 'add .', 'push', 'commit', 'reset --hard'):
        assert not check('git ' + args), args
    print('PASS Git permissions', case.cmd[-2], 'Node' if node else 'Python')


case = fixture['Rollback']()
for ps in ([False, True] if sys.platform == 'win32' else [False]):
    for node in (False, True):
        case.exercise(ps, verify)
