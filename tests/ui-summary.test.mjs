import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync, renameSync, rmSync, symlinkSync, unlinkSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const mods = join(root, 'herdr-ui', 'mods');
const read = path => readFileSync(path, 'utf8');
const source = read(join(mods, 'caliper-deck', 'summary.js'));
// Load the native mod's pure JS without changing the host's package/module settings.
const summary = await import('data:text/javascript;base64,' + Buffer.from(source).toString('base64'));
const { parseReport } = summary;

test('coordinator CLI -> actual JSON reader, isolated by terminal and worktree', t => {
  const cwd = mkdtempSync(join(root, '.summary-test-'));
  t.after(() => rmSync(cwd, { recursive: true, force: true }));
  const env = { ...process.env, PYTHONUTF8: '1' };
  for (const key of ['GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_COMMON_DIR']) delete env[key];
  const git = (...args) => {
    const result = spawnSync('git', args, { cwd, env, encoding: 'utf8' });
    assert.equal(result.status, 0, result.stderr);
    return result.stdout.trim();
  };
  git('init', '-q');
  const folder = join(cwd, '.git', 'caliper-runs');
  const send = (session, id, args, expected = 0, worktree = cwd) => {
    const result = spawnSync(process.env.PYTHON || (process.platform === 'win32' ? 'python' : 'python3'),
      [join(root, 'scripts', 'hc-report.py'), '--run-id', id, ...args],
      { cwd: worktree, env: { ...env, HC_TERMINAL_ID: session }, encoding: 'utf8' });
    assert.equal(result.status, expected, String(result.error || result.stderr));
  };
  const session = 'host/t8';
  const path = join(folder, encodeURIComponent(session) + '.json');
  send('', 'task', ['--goal', 'missing terminal'], 2);
  assert.equal(existsSync(folder), false);
  send(session, 'a', ['--goal', '接收溢出', '--stage', '复核', '--review', 'REVISE', '0', '1',
    '--gate', 'host', '0', 'ctest 32/32', '--gate', 'target', '2', 'build', '--gate', 'board', '?', 'offline']);
  const raw = read(path);
  const r = parseReport(raw, session);
  assert.equal(r.goal, '接收溢出');
  assert.equal(r.stage, '复核');
  assert.deepEqual(r.review, { verdict: 'REVISE', p0: 0, p1: 1 });
  assert.deepEqual(r.gates.map(g => g.code), [0, 2, null]);
  assert.equal(r.gates[0].evidence, 'ctest 32/32');
  assert.equal(parseReport(raw, 't8'), null);
  send('t8', 'b', ['--goal', 'parallel']);
  assert.equal(read(path), raw);
  send(session, 'a', ['--goal', 'bad', '--review', 'review', '1', '-1'], 2);
  send(session, 'a', ['--goal', 'bad', '--gate', 'A', '1', 'failed', '--gate', 'A', '0', 'passed'], 2);
  assert.equal(read(path), raw);
  send(session, 'c', ['--goal', 'new goal']);
  const next = parseReport(read(path), session);
  assert.equal(next.runId, 'c');
  assert.equal(next.gates, undefined);
  assert.equal(next.review, undefined);
  send(session, 'a', ['--clear'], 2);
  assert.equal(existsSync(path), true);
  send(session, 'c', ['--clear']);
  send(session, 'c', ['--clear']);
  assert.deepEqual(readdirSync(folder), ['t8.json']);
  assert.equal(git('status', '--porcelain'), '');
  const other = join(cwd, '另一个 worktree');
  const gitdir = join(cwd, 'separate metadata');
  git('init', '-q', '--separate-git-dir', gitdir, other);
  send('t8', 'd', ['--goal', 'other worktree'], 0, other);
  assert.equal(parseReport(read(join(gitdir, 'caliper-runs', 't8.json')), 't8').runId, 'd');
  assert.equal(parseReport(read(join(folder, 't8.json')), 't8').runId, 'b');
  const redirected = join(cwd, 'external');
  renameSync(folder, redirected);
  symlinkSync(redirected, folder, process.platform === 'win32' ? 'junction' : 'dir');
  send('t8', 'b', ['--clear'], 2);
  send('t8', 'new', ['--goal', 'redirected'], 2);
  assert.equal(parseReport(read(join(redirected, 't8.json')), 't8').runId, 'b');
  unlinkSync(folder);
  renameSync(redirected, folder);
  writeFileSync(path, '{"personal":true}');
  send(session, 'e', ['--goal', 'conflict'], 2);
  assert.equal(read(path), '{"personal":true}');
});

test('only direct live children of the focused coordinator appear, blocked first', () => {
  const space = { active: true, id: 's1', tabs: [{ id: 'a' }, { id: 'b' }], machine: null };
  const focus = { space: 's1', terminal: 't1' };
  const panes = [{ terminal: 't1', tab: 'a', cwd: '/repo' }, { terminal: 't2', tab: 'b' }, { terminal: 't9', tab: 'elsewhere' }];
  const terminal = (address, parent, status, extra = {}) => ({ address, parent, status, state: 'live', template: 'codex-impl', ...extra });
  const list = [terminal('t1'), terminal('t2'), terminal('t3', 't1', 'idle'), terminal('t4', 't2', 'working'),
    terminal('t5', 't1', 'blocked'), terminal('t6', 't1', 'working', { state: 'finished' }),
    terminal('t7', 't1', 'done'), terminal('t8', 't1', 'working', { labels: { 'herdr.space': 's2' } }),
    terminal('t9', 't1', 'working'), terminal('host/t10', 't1', 'working'), terminal('t11', 't5', 'working')];
  const select = f => summary.selectContext([space], f, panes, list);
  const ctx = select(focus);
  assert.deepEqual(ctx.workers.map(w => [w.address, w.status]), [['t5', 'blocked'], ['t7', 'done'], ['t3', 'idle']]);
  assert.equal(select({ ...focus, shown: 't5' }).key, ctx.key);
  assert.notEqual(select({ ...focus, terminal: 't2' }).key, ctx.key);
  assert.equal(select({ ...focus, space: 's2' }), null);
  assert.equal(select({ ...focus, terminal: 't9' }), null);
  assert.equal(select(null), null);
});

test('same paths on different hosts never share a session or a report', () => {
  const scope = host => summary.selectContext(
    [{ active: true, machine: host, id: 's', tabs: [{ id: 'tab' }] }],
    { space: 's', terminal: `${host}/t1` }, [{ terminal: `${host}/t1`, tab: 'tab', cwd: '/repo' }],
    ['lab', 'dev'].flatMap(name => [{ state: 'live', address: `${name}/t1` },
      { state: 'live', address: `${name}/t2`, parent: `${name}/t1` }]));
  assert.notEqual(scope('lab').key, scope('dev').key);
  assert.deepEqual(scope('lab').workers.map(w => w.address), ['lab/t2']);
  assert.equal(scope('lab').on, 'lab');
  assert.equal(summary.reportPath('/repo/.git', scope('lab').localSession), '/repo/.git/caliper-runs/t1.json');
  assert.equal(summary.reportPath('../git', 't1'), null);
});

test('late report reads cannot overwrite the new coordinator or a closed view', async () => {
  const { runInNewContext } = await import('node:vm');
  const jobs = [], reads = [];
  let id = 't1';
  const host = {
    ...summary, View: class {}, checking: () => false, window: () => ({ visible: true }),
    layout: () => ({ id: 'panel', children: [{ id: 'panel-body', active: 'caliper' }] }),
    spaces: () => [{ active: true, machine: null, id: 's', tabs: [{ id: 'a' }] }],
    panes: () => [{ terminal: id, tab: 'a', cwd: '/repo' }], focused: () => ({ space: 's', terminal: id }),
    terminals: () => [{ address: id, state: 'live' }], exec: async () => ({ code: 0, stdout: '/repo/.git\n' }),
    readTextFile: path => new Promise(resolve => reads.push({ path, resolve })),
  };
  // Herdr injects these modules at runtime. Keep the actual loader and selection logic.
  const module = read(join(mods, 'caliper-deck', 'report.js')).replace(/^import .*;$/gm, '').replace(/^export /gm, '');
  const { ReportView, current } = runInNewContext(module + '\n;({ ReportView, current })', host);
  const cx = { spawn: fn => jobs.push(fn(cx)), notify() {}, timer: { after: () => ({ cancel() {} }) } };
  const view = new ReportView();
  const payload = session => JSON.stringify({ schema: 1, session, runId: 'a', goal: session, updatedAt: new Date().toISOString() });
  for (id of ['t1', 't2']) {
    assert.equal(view.snapshot(current(), cx), null);
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(reads.at(-1).path, `/repo/.git/caliper-runs/${id}.json`);
  }
  reads[1].resolve(payload('t2'));
  await jobs[1];
  reads[0].resolve(payload('t1'));
  await jobs[0];
  assert.equal(view.snapshot(current(), cx).goal, 't2');
  id = 't3';
  view.snapshot(current(), cx);
  await new Promise(resolve => setImmediate(resolve));
  view.close();
  reads[2].resolve(payload('t3'));
  await jobs[2];
  assert.equal(view.source, null);
});

test('preview stays inside the source folder, with a separate rule for briefs', async () => {
  const paths = read(join(mods, 'caliper-links', 'paths.js'));
  const { previewPath } = await import('data:text/javascript;base64,' + Buffer.from(paths).toString('base64'));
  assert.equal(previewPath('/repo/src/main.c', '/repo'), '/repo/src/main.c');
  assert.equal(previewPath('/repo/.git/caliper-briefs/test.md', '/repo/.git', true), '/repo/.git/caliper-briefs/test.md');
  for (const file of ['/other/file.md', '/repo2/file.md', '/repo/../outside.md', '/repo/.env.json',
    '/repo/.git/config.txt', '/repo/caliper-runs/t1.json', '/repo/CON.txt', '//remote/path.md', '/repo/file.js:stream.txt']) {
    assert.equal(previewPath(file, '/repo'), null, file);
  }
  assert.equal(previewPath('/repo/.git/config.md', '/repo/.git', true), null);
});

test('the shipped layout and every mod expose observation and navigation only', () => {
  // Herdr confines imports to each mod's own folder. Both consumers must agree.
  for (const file of ['summary.js', 'report.js']) {
    assert.equal(read(join(mods, 'caliper-status', file)), read(join(mods, 'caliper-deck', file)), file);
  }
  const layout = JSON.parse(read(join(root, 'herdr-ui', 'layouts', 'caliper.json')));
  const find = (node, id) => node?.id === id ? node : node?.children?.map(c => find(c, id)).find(Boolean);
  assert.equal(find(layout, 'panel')?.hidden, true);
  for (const name of readdirSync(mods)) {
    const dir = join(mods, name);
    const manifest = JSON.parse(read(join(dir, 'mod.json')));
    for (const item of manifest.palette || []) {
      assert.match(item.command, /^(layout\.(toggle|select|show|hide)|caliper-deck\.(toggle_lang|show_summary))$/);
    }
    for (const file of readdirSync(dir).filter(f => f.endsWith('.js'))) {
      const js = read(join(dir, file));
      for (const [, dependency] of js.matchAll(/\bfrom\s*["'](\.[^"']+)["']/g)) {
        assert.ok(existsSync(join(dir, dependency)), `${name}/${file} requires ${dependency}`);
      }
      assert.doesNotMatch(js, /\b(hc|writeTextFile|sendKeys|fetch|setAgentOrder)\s*\(|run_gates|clean_done|git add|AGENTS\.md|pipeline\.json/);
      for (const [, args] of js.matchAll(/\bexec\(([^)]*)\)/g)) {
        assert.match(args, /^["']git["'],\s*\[["']rev-parse["'],\s*["']--absolute-git-dir["']\]/);
      }
      for (const [, action] of js.matchAll(/\brun\(\s*["']([^"']+)/g)) {
        assert.match(action, /^(layout\.(toggle|select|show|hide)|terminal\.peek|agent\.focus)$/);
      }
    }
  }
});

test('invalid, out-of-date and future snapshots never supply evidence', () => {
  const now = Date.parse('2026-01-01T12:00:00Z');
  const base = { schema: 1, session: 't4', runId: 'job', goal: 'test', updatedAt: new Date(now).toISOString() };
  const parse = change => parseReport(JSON.stringify({ ...base, ...change }), 't4', now);
  assert.equal(parse({}).runId, 'job');
  for (const change of [{ schema: 2 }, { session: 't5' }, { runId: ' ' }, { updatedAt: 'bad' },
    { updatedAt: '2026-01-01T11:30:00Z' }, { updatedAt: '2026-01-01T12:01:00Z' },
    { gates: [{ name: 'build', code: '0' }] }, { review: { verdict: 'APPROVE', p0: -1, p1: 0 } }]) {
    assert.equal(parse(change), null);
  }
  for (const bad of ['{', 'null', '[]', '', undefined]) assert.equal(parseReport(bad, 't4', now), null);
});
