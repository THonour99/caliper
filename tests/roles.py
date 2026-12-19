"""Exercise the packaged installers without a network, live Herdr or programming CLIs."""
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tarfile
import zipfile

fixture = runpy.run_path(str(Path(__file__).with_name('install-rollback.py')))
case = fixture['Rollback']()
roles = {
    'codex-search': 'researcher', 'codex-arch': 'architect',
    'codex-impl': 'engineer', 'codex-impl-high': 'engineer', 'codex-verify': 'verifier',
    'codex-review': 'reviewer', 'codex-review-high': 'reviewer',
    'claude-review': 'reviewer', 'grok-review': 'reviewer', 'agy-hydrogen-review': 'reviewer',
}
base = set(roles) - {'codex-review-high', 'claude-review', 'grok-review', 'agy-hydrogen-review'}


def run(*args, command=None):
    result = subprocess.run((command or case.cmd) + list(args), cwd=case.kit, env=case.env,
                            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    print(case.cmd[-2], args, 'exit', result.returncode, flush=True)
    assert result.returncode == 0, result.stdout.decode(errors='replace')
    assert not list(case.temp.iterdir())
    assert not case.agy.parent.exists()
    return result.stdout


def check(profile, extra, hydrogen=False):
    names = base | {extra}
    if hydrogen:
        names.add('agy-hydrogen-review')
    assert {p.stem for p in case.tpl.glob('*.md')} == names
    skill = (case.skill / 'SKILL.md').read_text(encoding='utf-8')
    binding = skill.split('## Local Machine Profile Binding (Auto-Generated)\n')[1]
    assert profile in binding and 'same-vendor' in binding and 'heterogeneous' in binding
    assert len(skill.splitlines()) <= 120
    for name in names:
        text = (case.tpl / (name + '.md')).read_text(encoding='utf-8')
        body = (case.kit / 'roles' / (roles[name] + '.md')).read_text(encoding='utf-8')
        assert name in binding and text.endswith(body) and text.count(body) == 1, name
        assert 'caliper-role:' not in text and text.startswith('---\nname: ' + name + '\n')
        assert all(s in text for s in ('completed', 'partial', 'blocked', 'follow-up guidance', 'sub-agents'))
        cmd = text.split('\ncommand: ')[1].splitlines()[0]
        if name.startswith('codex-'):
            mode = 'workspace-write' if roles[name] in ('engineer', 'verifier') else 'read-only'
            model = 'search-v2' if name == 'codex-search' else 'vendor/main:1'
            assert cmd.startswith(f'codex --no-daemon --sandbox {mode} -m {model} '), cmd
            assert 'service_tier' not in cmd and ', Standard,' in text
        else:
            assert 'plan' in cmd and 'vendor/main' not in text
        if name == 'agy-hydrogen-review':
            assert 'NO SHELL COMMANDS' in text and '.diff' in text and '--model gemini-helium-high' in cmd


def bootstrap():
    # Replace only the download transport. Use real archive extraction and package discovery.
    root = case.kit.parent
    entry = root / case.cmd[-2]
    shutil.copyfile(case.kit / entry.name, entry)
    if case.ps:
        archive = root / 'source.zip'
        with zipfile.ZipFile(archive, 'w') as z:
            for p in case.kit.rglob('*'):
                if p.is_file():
                    z.write(p, Path('caliper-test') / p.relative_to(case.kit))
        command = case.cmd[:case.cmd.index('-File')] + ['-Command', (
            'function Invoke-WebRequest($Uri,$OutFile,[switch]$UseBasicParsing) { '
            'if ($Uri -notlike "*/refs/tags/v1.2.3.zip") { throw $Uri }; '
            '[IO.File]::Copy($env:SOURCE_ARCHIVE,$OutFile) }; & ../install.ps1 -NonInteractive')]
    else:
        archive = root / 'source.tar.gz'
        with tarfile.open(archive, 'w:gz') as tar:
            tar.add(case.kit, 'caliper-test')
        command = case.cmd[:-2] + ['-c', (
            'curl() { [[ $2 == */refs/tags/v1.2.3.tar.gz ]] && cat "$SOURCE_ARCHIVE"; }; '
            'source ../install.sh --yes')]
    case.env.update(SOURCE_ARCHIVE=str(archive), CALIPER_REF='v1.2.3')
    assert b'[Bootstrap]' in run(command=command)
    assert (case.skill / 'references/methods.md').is_file()
    assert (case.init_skill / 'SKILL.md').is_file()


def exercise():
    env = case.env
    for key in list(env):
        if key.startswith('CALIPER_'):
            del env[key]
    env.update(CALIPER_PROFILE='gpt-only', CALIPER_MAIN_MODEL='vendor/main:1',
               CALIPER_SEARCH_MODEL='search-v2', CALIPER_FAST='0', CALIPER_CODEX_AGENTS='1')
    case.codex.mkdir()
    agents = case.codex / 'AGENTS.md'
    agents.write_bytes(b'personal\r\n<!-- caliper:start -->\r\nold 1-2 line rule\r\n<!-- caliper:end -->\r\n')
    bootstrap()
    check('gpt-only', 'codex-review-high')
    for key in ('CALIPER_MAIN_MODEL', 'CALIPER_SEARCH_MODEL', 'CALIPER_FAST', 'CALIPER_PROFILE'):
        del env[key]
    run()
    check('gpt-only', 'codex-review-high')
    trigger = agents.read_text(encoding='utf-8')
    assert trigger.startswith('personal\n') and trigger.count('<!-- caliper:start -->') == 1
    assert '1-2 line' not in trigger and 'SKILL.md' in trigger and 'caliper-init/SKILL.md' in trigger
    init_dst = case.init_skill / 'SKILL.md'
    init_src = (case.kit / 'skills/caliper-init/SKILL.md').read_bytes().replace(b'\r\n', b'\n')
    assert init_dst.read_bytes() == init_src
    custom_init = case.init_skill / 'custom-note.md'
    custom_init.write_bytes(b'keep init note\n')
    env['CALIPER_PROFILE'] = 'gemini-gpt'
    run('-InstallHydrogenReview' if case.ps else '--install-hydrogen-review')
    check('gemini-gpt', 'codex-review-high', True)
    for profile in ('claude', 'grok'):
        env['CALIPER_PROFILE'] = profile
        run()
        check(profile, profile + '-review', True)
    # Preserve both edits to a previously managed file and an independent same-name file.
    edited = case.tpl / 'grok-review.md'
    other = case.tpl / 'codex-review-high.md'
    edited.write_bytes(edited.read_bytes() + b'personal\n')
    original = edited.read_bytes()
    other.write_bytes(b'unmanaged')
    env.update(CALIPER_PROFILE='gpt-only', CALIPER_MAIN_MODEL='gpt-6.2-sol')
    assert b'Preserved' in run()
    assert not (case.tpl / 'agy-hydrogen-review.md').exists()
    assert 'model_reasoning_effort=low' in (case.tpl / 'codex-verify.md').read_text(encoding='utf-8')
    assert 'codex-review-high' not in (case.skill / 'SKILL.md').read_text(encoding='utf-8').split('## Local Machine')[-1]
    # Verify upgrade removes known retired wrapper scripts, preserves custom user files,
    # and removes scripts/ once empty.
    scripts_dir = case.skill / 'scripts'
    scripts_dir.mkdir(parents=True, exist_ok=True)
    (scripts_dir / 'hc-spawn.sh').write_bytes(b'old\n')
    (scripts_dir / 'hc-report.py').write_bytes(b'old\n')
    custom_script = scripts_dir / 'custom-user.sh'
    custom_script.write_bytes(b'keep me\n')
    assert b'Preserved custom file' in run()
    assert not (scripts_dir / 'hc-spawn.sh').exists() and not (scripts_dir / 'hc-report.py').exists()
    assert custom_script.read_bytes() == b'keep me\n'
    custom_script.unlink()
    (scripts_dir / 'hc-send.ps1').write_bytes(b'old\n')
    run()
    assert not scripts_dir.exists()
    # Verify 'default' model omits -m so Codex inherits ~/.codex/config.toml.
    env.update(CALIPER_MAIN_MODEL='default', CALIPER_SEARCH_MODEL='default')
    run()
    for name in ('codex-impl', 'codex-search', 'codex-verify'):
        txt = (case.tpl / (name + '.md')).read_text(encoding='utf-8')
        assert ' -m ' not in txt.split('\ncommand: ')[1].splitlines()[0], name
        assert '(default,' in txt, name
    run('-Uninstall' if case.ps else '--uninstall')
    assert agents.read_text(encoding='utf-8') == 'personal\n'
    assert set(case.tpl.iterdir()) == {edited, other}
    assert edited.read_bytes() == original and other.read_bytes() == b'unmanaged'
    assert not init_dst.exists() and custom_init.read_bytes() == b'keep init note\n'
    # Clean uninstall removes caliper-init directory once no custom files remain.
    custom_init.unlink()
    run()
    assert init_dst.is_file()
    # Locally modified caliper-init/SKILL.md must be preserved across upgrade and uninstall.
    edited_init = init_dst.read_bytes() + b'\n<!-- personal -->\n'
    init_dst.write_bytes(edited_init)
    assert b'Preserved' in run()
    assert init_dst.read_bytes() == edited_init
    run('-Uninstall' if case.ps else '--uninstall')
    assert init_dst.read_bytes() == edited_init
    # Pre-existing unmanaged caliper-init/SKILL.md must also be preserved on fresh install and uninstall.
    init_dst.write_bytes(b'unmanaged-init\n')
    assert b'Preserved' in run()
    assert init_dst.read_bytes() == b'unmanaged-init\n'
    run('-Uninstall' if case.ps else '--uninstall')
    assert init_dst.read_bytes() == b'unmanaged-init\n'
    # Removing the unmanaged file lets a clean install manage and cleanly uninstall caliper-init.
    init_dst.unlink()
    case.init_skill.rmdir()
    run()
    assert init_dst.is_file()
    # Linked ancestor/destination on uninstall must never delete external targets.
    ext_init = case.kit.parent / 'external-init'
    ext_init.mkdir()
    ext_skill = ext_init / 'SKILL.md'
    ext_skill.write_bytes(init_dst.read_bytes())
    init_dst.unlink()
    case.init_skill.rmdir()
    if fixture['WINDOWS']:
        subprocess.run([case.env['COMSPEC'], '/d', '/c', 'mklink', '/J', str(case.init_skill), str(ext_init)],
                       cwd=case.kit, env=case.env, check=True, stdout=subprocess.PIPE)
    else:
        case.init_skill.symlink_to(ext_init, target_is_directory=True)
    try:
        run('-Uninstall' if case.ps else '--uninstall')
        assert ext_skill.is_file()
    finally:
        if fixture['WINDOWS']:
            case.init_skill.rmdir()
        else:
            case.init_skill.unlink()
        shutil.rmtree(ext_init)
    # Hard-linked caliper-init/SKILL.md and linked ancestor (.agents/skills) must never be deleted on uninstall.
    run()
    assert init_dst.is_file()
    ext_hl = case.kit.parent / 'external-hardlink.md'
    ext_hl.write_bytes(init_dst.read_bytes())
    init_dst.unlink()
    os.link(ext_hl, init_dst)
    try:
        run('-Uninstall' if case.ps else '--uninstall')
        assert init_dst.is_file() and ext_hl.samefile(init_dst)
    finally:
        init_dst.unlink()
        ext_hl.unlink()
        case.init_skill.rmdir()
    run()
    skills_dir = case.skill.parent
    ext_skills = case.kit.parent / 'external-skills'
    shutil.move(str(skills_dir), str(ext_skills))
    if fixture['WINDOWS']:
        subprocess.run([case.env['COMSPEC'], '/d', '/c', 'mklink', '/J', str(skills_dir), str(ext_skills)],
                       cwd=case.kit, env=case.env, check=True, stdout=subprocess.PIPE)
    else:
        skills_dir.symlink_to(ext_skills, target_is_directory=True)
    try:
        run('-Uninstall' if case.ps else '--uninstall')
        assert (ext_skills / 'caliper/SKILL.md').is_file()
        assert (ext_skills / 'caliper-init/SKILL.md').is_file()
    finally:
        if fixture['WINDOWS']:
            skills_dir.rmdir()
        else:
            skills_dir.unlink()
        shutil.move(str(ext_skills), str(skills_dir))
    run('-Uninstall' if case.ps else '--uninstall')
    assert not case.init_skill.exists()


def migrate():
    # Use a small, known historical payload so the test works in a shallow checkout.
    from hashlib import sha256
    for key in list(case.env):
        if key.startswith('CALIPER_'):
            del case.env[key]
    case.env['CALIPER_PROFILE'] = 'claude'
    case.skill.mkdir(parents=True)
    (case.skill / '.kit-version').write_bytes(b'1.3.0\n')
    (case.skill / '.kit-config').write_bytes(
        b'PROFILE=gpt-only\nCODEX_MAIN_MODEL=custom-main\nCODEX_SEARCH_MODEL=search\nENABLE_FAST=0\n')
    case.tpl.mkdir(parents=True)
    manifest = []
    preserved = {}
    for name in ('codex-review-high', 'codex-impl', 'codex-search', 'codex-review'):
        path = case.tpl / (name + '.md')
        stock = (case.kit / 'herdr-templates' / path.name).read_text(encoding='utf-8').split('<!--')[0] + 'legacy\n'
        manifest.append(sha256(stock.encode()).hexdigest() + '  ' + path.name)
        model = 'search' if name == 'codex-search' else 'custom-main'
        old = stock.replace('gpt-6.3-astra', model).replace(', Fast,', ', Standard,').replace(' -c service_tier=priority', '')
        if name == 'codex-review-high':
            old = old.replace(' -m custom-main ', ' -m gpt-6.3-astra ')
        if name == 'codex-impl':
            old = old.replace('(custom-main,', '(gpt-6.3-astra,')
        if name == 'codex-search':
            old = old.replace(', Standard,', ', Fast,')
        path.write_bytes(old.encode())
        if name != 'codex-review':
            preserved[path] = path.read_bytes()
    (case.kit / 'roles/legacy.sha256').write_bytes(('\n'.join(manifest) + '\n').encode())
    run()
    assert 'legacy' not in (case.tpl / 'codex-review.md').read_text(encoding='utf-8')
    for path, original in preserved.items():
        assert path.is_file() and path.read_bytes() == original, path.name
    run('-Uninstall' if case.ps else '--uninstall')
    assert {p: p.read_bytes() for p in case.tpl.iterdir()} == preserved


def check_role_metadata():
    integrity = runpy.run_path(str(case.kit / 'scripts/check_kit_integrity.py'))
    validate = integrity['check_templates']
    errors = []
    validate(errors)
    assert not errors, errors
    for name, flag in (('grok-review', '--reasoning-effort low'), ('claude-review', '--effort medium'),
                       ('codex-review', 'model_reasoning_effort=medium')):
        path = case.kit / 'herdr-templates' / (name + '.md')
        original = path.read_text(encoding='utf-8')
        for bad in (flag.replace('medium', 'xhigh').replace(' low', ' xhigh'), flag + ' ' + flag):
            path.write_bytes(original.replace(flag, bad).encode())
            errors = []
            validate(errors)
            assert any(path.name in error and 'effort' in error for error in errors), (name, bad, errors)
        path.write_bytes(original.encode())
    bump = runpy.run_path(str(case.kit / 'scripts/check_release_version.py'))['recommend_bump']
    for path in ('roles/reviewer.md', 'roles/legacy.sha256'):
        assert bump([dict(sha='sample', subject='fix: role', body='', files=[path])])[0] == 'PATCH'


case.exercise(False, check_role_metadata)
for ps in ([True, False] if fixture['WINDOWS'] else [False]):
    case.exercise(ps, migrate)
    case.exercise(ps, exercise)
print('PASS roles')
