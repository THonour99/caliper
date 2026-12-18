"""Run with Python 3.8+. On Windows use Git Bash and Windows PowerShell 5.1."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = os.name == 'nt'


def exercise(base, ps):
    home, app, temp, tools, kit = (base / n for n in ('home', 'custom app', 'tmp', 'bin', 'kit'))
    for folder in (home, temp, tools, kit, home / 'appdata', home / 'local'):
        folder.mkdir()
    for name in ('skills', 'scripts', 'roles', 'herdr-templates', 'herdr-ui'):
        shutil.copytree(ROOT / name, kit / name)
    for name in ('VERSION', 'install.sh', 'install.ps1'):
        shutil.copyfile(ROOT / name, kit / name)
    env = {k: v for k, v in os.environ.items() if k.upper() in
           ('SYSTEMROOT', 'WINDIR', 'COMSPEC', 'PATHEXT', 'SYSTEMDRIVE', 'OS')}
    env.update(HOME=str(home), USERPROFILE=str(home), APPDATA=str(home / 'appdata'),
               LOCALAPPDATA=str(home / 'local'), HERDR_APP_HOME=str(app),
               TEMP=str(temp), TMP=str(temp), TMPDIR=str(temp), CALIPER_PROFILE='gpt-only')
    if ps:
        env['PATH'] = str(tools) + ';' + env['SYSTEMROOT'] + r'\System32'
        (tools / 'hc.cmd').write_bytes(b'@echo fake-hc %*\r\n')
        cmd = [shutil.which('powershell.exe'), '-NoProfile', '-NonInteractive', '-ExecutionPolicy',
               'Bypass', '-File', 'install.ps1']
        yes, on, off, reset, remove = '-NonInteractive', '-InstallHerdrUI', '-NoHerdrUI', '-Reconfigure', '-Uninstall'
    else:
        bash = shutil.which('bash')
        if WINDOWS:
            # Never fall back to WSL, where the Windows home overrides may be lost.
            cygpath = Path(shutil.which('cygpath') or Path(shutil.which('git')).parents[1] / 'usr/bin/cygpath.exe')
            bash = str(cygpath.with_name('bash.exe'))
            assert cygpath.is_file() and Path(bash).is_file()
            env['PATH'] = str(tools) + ';' + str(cygpath.parent)
        else:
            env['PATH'] = str(tools) + ':/usr/bin:/bin'
        (tools / 'hc').write_bytes(b'#!/bin/sh\necho fake-hc "$@"\n')
        (tools / 'hc').chmod(0o755)
        cmd = [bash, '--noprofile', '--norc', 'install.sh']
        yes, on, off, reset, remove = '--yes', '--install-herdr-ui', '--no-herdr-ui', '--reconfigure', '--uninstall'
    skill = home / '.agents/skills/caliper'
    config = skill / '.kit-config'
    ui = kit / 'herdr-ui'
    files = [f.relative_to(ui) for pattern in ('mods/**/*.js', 'mods/**/mod.json', 'layouts/caliper.json')
             for f in ui.glob(pattern)]
    assert Path('mods/caliper-deck/report.js') in files and Path('mods/caliper-deck/summary.js') in files

    def run(choice, *flags, value=None):
        child = env.copy()
        if value is not None:
            child['CALIPER_HERDR_UI'] = value
        result = subprocess.run(cmd + list(flags), cwd=kit, env=child, stdin=subprocess.DEVNULL,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        print(cmd[-1], flags, value, 'exit', result.returncode, flush=True)
        assert result.returncode == 0, result.stdout.decode(errors='replace')
        assert not (home / '.gemini').exists() and not (home / '.config/herdr-app').exists()
        if remove in flags:
            assert not skill.exists()
            return
        assert b'fake-hc templates' in result.stdout, result.stdout
        assert f'INSTALL_HERDR_UI={choice}' in config.read_text().splitlines()
        for helper in ('hc-report.py', 'hc-scope.py'):
            assert (skill / 'scripts' / helper).read_bytes() == (kit / 'scripts' / helper).read_bytes()

    def check_files():
        for rel in files:
            assert (app / rel).read_bytes() == (ui / rel).read_bytes(), rel

    refs = kit / 'skills/caliper/references'
    nested = refs / 'methods/deeper/test case.md'
    nested.parent.mkdir(parents=True)
    nested.write_bytes(b'nested\n')
    run(0, yes)
    installed = skill / 'references'
    assert (installed / 'methods').is_dir()
    assert {p.relative_to(installed): p.read_bytes() for p in installed.rglob('*.md')} == {
        p.relative_to(refs): p.read_bytes() for p in refs.rglob('*.md')}
    nested.unlink()
    assert not app.exists()
    config.write_bytes(b'PROFILE=gpt-only\r\n')
    run(0)
    assert not (installed / nested.relative_to(refs)).exists()
    assert not app.exists()
    run(1, on, value='0')
    check_files()
    # B contains byte-identical files, including unchanged legacy files, but
    # has no receipt. Neither disabling there nor returning to A may adopt B.
    other = base / 'other app'
    for rel in files:
        (other / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(app / rel, other / rel)
    env['HERDR_APP_HOME'] = str(other)
    run(0, off)
    for rel in files:
        assert (other / rel).read_bytes() == (ui / rel).read_bytes(), rel
    env['HERDR_APP_HOME'] = os.path.relpath(app, kit)
    run(1, on)
    check_files()
    env['HERDR_APP_HOME'] = str(app)
    extra = app / 'mods/caliper-deck/my.js'
    extra.write_bytes(b'user')
    report = ui / 'mods/caliper-deck/report.js'
    original = report.read_bytes()
    report.write_bytes(original + b'\n// upgrade\n')
    run(1)
    check_files()
    report.unlink()
    run(1)
    assert not (app / report.relative_to(ui)).exists()
    report.write_bytes(original)
    run(1)
    check_files()
    run(0, value='0')
    assert all(not (app / f).exists() for f in files)
    run(1, value='1')
    check_files()
    run(0, off, value='1')
    run(0)
    assert all(not (app / f).exists() for f in files)
    run(1, on)
    run(0, reset, yes)
    assert all(not (app / f).exists() for f in files)
    # Legacy installer stored only the selection, including on CRLF checkouts.
    config.write_bytes(b'PROFILE=gpt-only\r\nINSTALL_HERDR_UI=1\r\n')
    legacy = app / 'mods/caliper-status/mod.json'
    legacy.write_bytes(b'{\r\n  "place": "none"\r\n}\r\n')
    (ui / 'mods/caliper-status/mod.json').write_bytes(b'{"place":"none"}\n')
    original_legacy = legacy.read_bytes()
    old_layout = app / 'layouts/caliper.json'
    old_layout.write_bytes(b'personal layout')
    run(1)
    assert not (app / '.caliper-ui.sha256').exists()
    assert old_layout.read_bytes() == b'personal layout' and legacy.read_bytes() == original_legacy
    old_layout.unlink()
    run(0, remove)
    assert legacy.read_bytes() == original_legacy
    skill.mkdir(parents=True, exist_ok=True)
    config.write_bytes(b'PROFILE=gpt-only\r\nINSTALL_HERDR_UI=1\r\n')
    run(1, on)
    check_files()
    edited = app / 'mods/caliper-deck/main.js'
    layout = app / 'layouts/caliper.json'
    edited.write_bytes(b'my code')
    layout.write_bytes(b'my layout')
    run(1)
    run(0, off)
    run(1, on)
    run(0, remove)
    run(0, remove)
    assert extra.read_bytes() == b'user' and edited.read_bytes() == b'my code'
    assert layout.read_bytes() == b'my layout'
    assert all(not (app / f).exists() for f in files if app / f not in (edited, layout))


if __name__ == '__main__':
    for windows_ps in ([True, False] if WINDOWS else [False]):
        with tempfile.TemporaryDirectory(dir=ROOT, prefix='.ui-test-') as work:
            exercise(Path(work), windows_ps)
    print('PASS ui-install')
