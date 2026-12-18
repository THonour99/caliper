# Native Herdr coordination

Use native `hc` and `herdr-app` commands directly (`hc --skill` / `herdr-app --skill` are authoritative).

## 1. Launch and verify delivery

Check `hc templates` first, then start each agent interactively in the background with explicit name, working directory and labels:

```sh
hc run --bg --json --name callers --cwd "$PWD" \
  --label caliper.role=search --label caliper.tier=low \
  codex-search "Trace callers of parseConfig in the enabled build. Read only. Return paths and gaps."
```

- `hc` automatically wraps messages from a parent terminal in `<hc from="$HC_TERMINAL_ID" reach="hc send $HC_TERMINAL_ID when done or stuck">...</hc>`. If `notes = false` is configured in `herdr-core/config.toml`, those tags are omitted; either name the return address in the brief or collect results via `hc wait` + `hc read`.
- Inspect `first_message` in the JSON receipt:
  - `sent: false` or `status: blocked`: **never** press Enter blindly or use `--force`. Run `hc read <t>` to see the dialog (e.g. a trust or permission prompt) and handle or escalate it to the user.
  - `sent: true, started: false` while `state: live` and not `blocked` (common on Windows ConPTY with Codex TUI paste handling): inspect with `hc read <t>` first to verify the text sitting at Codex's `›` box is the exact prompt you just dispatched—never touch a user's draft or an unconfirmed dialog. Send at most **one** `hc keys <t> enter`, then re-check `hc get <t>` or `hc wait <t>` to confirm it moved to `working`. Never blindly resend the full prompt.

## 2. Long or remote briefs (`hc put`)

For long, multi-line or cross-machine briefs, put the file beside the target terminal instead of writing into `.git/`:

```sh
hc put --json <t> /path/to/brief.md   # returns {"path":"..."} accessible on <t>'s machine
hc send --json <t> "Read <returned-path> and execute the brief."
```

Even `codex --sandbox read-only` can read files delivered by `hc put` on its machine. For a first-turn brief that must stay read-only without extra files, keep the task concise inline in `hc run`.

## 3. Slow commands, steering and waiting

- **Do not block yourself on slow builds, tests or CI watches**: run them in a background `hc` terminal so you stay reachable for child reports and can do parallel work. Omit `--rm` whenever you need to read logs, warning counts, memory stats or failure details afterward (`--rm` discards the terminal as soon as its exit code is collected):
  ```sh
  # When output/evidence must be inspected (tests, compilers, linters):
  hc run --bg --no-notify --name tests -- cargo test
  hc wait tests
  hc read tests --lines 100
  hc rm tests

  # When only the exit code matters (or the build tool saves its own log):
  hc run --bg --rm --no-notify --name check -- <command>
  hc wait check
  ```
- **Steer an active turn**: `hc send --json --if working <t> "<delta constraint>"`. Check the result rather than assuming incorporation from the send receipt.
- **Assign follow-up after a turn ends**: `hc send --json --wait <t> "<follow-up>"` (keep one dispatcher per pane).
- **Wait once per tool call**: use `hc wait --children all` (wait for every helper) or `hc wait --children any` (next event). Never loop `hc wait` inside one shell call.
  - On `reason: message`, end the tool call so the `<hc from="...">` report arrives in your next turn.
  - On `reason: timeout`, reassess progress and wait again in a new call if needed.
  - On `not_started` or `blocked`, run `hc read <t>` first.
- Clean up only terminals you started once results are collected: `hc kill <t> && hc rm <t>`.

## 4. Parallel write isolation (`git worktree`)

Workers edit in place by default. When two writers genuinely contend on overlapping files or build artifacts in a Git repo, isolate the second writer with native `git worktree` (preserves full Git history and tests). Note that `HEAD` does **not** include uncommitted edits in the main checkout—confirm or sync any uncommitted prerequisites the worker depends on first:

```sh
git worktree add --detach ../repo-wt-fix HEAD
hc run --bg --json --name fix --cwd ../repo-wt-fix codex-impl "<task>"
# Inspect staged, unstaged, untracked and binary changes before integrating:
git -C ../repo-wt-fix status --short
patch="$(mktemp)"
git -C ../repo-wt-fix diff --binary HEAD > "$patch"
if [[ -s "$patch" ]]; then git apply --check "$patch" && git apply "$patch"; fi
rm -f -- "$patch"
# Copy any reviewed new untracked files and verify the integrated result in the main checkout.
# Only after confirming all wanted edits are integrated (and authorized to discard the dirty scratch copy):
git worktree remove --force ../repo-wt-fix
```

Never let two writers edit the same file concurrently without clear ownership. Integrate shared changes once and test the combined result in the main checkout.

## 5. Session handoff

For read-only work, hand off directly in conversation. When switching coordinators mid-task on a live workspace:

1. Gather objective state with `git status --short`, `git branch --show-current`, `git rev-parse --short HEAD` and `hc ls --json`. Confirm pane ownership by `parent`, `cwd` and actual task (`hc ls` lists all live terminals across projects).
2. Account for terminal lifetime: child panes terminate when their parent ends unless started with `--outlive-parent`. If active writers remain under the old lead, wait for them to finish or explicitly verify lifecycle impact before closing the old lead.
3. Write a concise handoff summary (see [briefs](briefs.md#handoff)). The new lead does not inherit old parent links, must re-verify live panes, marks uncertain status as `UNVERIFIED` and never spawns duplicate writers.
4. Optionally open a new coordinator tab in Herdr App:

```sh
# Antigravity coordinator:
herdr-app do tab.new --name "resume" --folder "$PWD" --argv '["agy"]' --task "Read the handoff summary at <path> and continue from Next action."
# Codex coordinator (gpt-only):
herdr-app do tab.new --name "resume" --folder "$PWD" --argv '["codex","--no-daemon"]' --task "Read the handoff summary at <path> and continue from Next action."
```

## 6. Adapt and reconcile

- When requirements change, identify affected owners, guide those still working, preserve useful work and avoid duplicate writers.
- For partial or blocked work, isolate the missing dependency, ask the original owner a precise follow-up or disclose the genuine gap.
- Combine compatible findings and revisit disagreements against the same revision, configuration and observed behavior. Prefer the smallest discriminating check; a vote never settles a technical fact.
