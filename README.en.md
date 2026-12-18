<div align="center">

<a href="#on-the-back-of-the-caliper"><img src="docs/assets/wordmark.svg" width="224" height="60" alt="Caliper"></a>

Bring a few models together in Herdr to fix a bug.

[![CI](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml) [![Release](https://img.shields.io/github/v/release/kovarit/caliper?label=release&color=168673)](https://github.com/kovarit/caliper/releases) [![MIT](https://img.shields.io/badge/license-MIT-486575)](LICENSE)

[简体中文](README.md) · **English**　｜　[Quick install](#quick-install) · [Take a guess](#which-pane-comes-with-you) · [See the UI](#follow-the-work-in-herdr) · [Handbook in Chinese](docs/USAGE.md)

</div>

![Two Herdr terminals check handoff behavior and templates in parallel. Both exit with code 0.](docs/assets/checks.en.gif)

The [handoff regression](tests/handoff.py) and [template check](scripts/check_kit_integrity.py) both passed with exit code `0`.

<sub>Animation recreated from two real `hc run` outputs on Windows. The handoff test supplies a simulated pane list.</sub>

## Does a one-line fix need five models?

Nope. You can start with Codex alone.

Caliper gives the coordinator in Herdr a [collaboration guide](skills/caliper/SKILL.md) and [role templates](herdr-templates/). Fixing a typo? The coordinator can handle it. Changing an interface shared by two modules? One pane can trace existing callers while another checks compatibility.

> **You**　Retry a timeout once in module A.
>
> **Researcher**　A and B share a send function. A retry there would affect B too.
>
> **You**　Hang on. B must never send a second request.
>
> **Coordinator**　I’ll pass that constraint to the active implementer. We’ll count the requests from A and B separately.

That’s [mid-task steering](docs/USAGE.md#4-选择协作方式). The example continues the current turn. The final check still has to show two requests from A after a timeout and just one from B.

## Quick install

Start with **Herdr Core, `hc` and Codex CLI**. On Windows, Git for Windows provides the required `sh.exe`. [Check prerequisites](docs/USAGE.md#1-环境准备).

**Windows · PowerShell**

```powershell
irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
```

**macOS / Linux · Bash**

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh | bash
```

These commands install from remote `main`. To use the version in your checkout, run [`.\install.ps1`](install.ps1) or [`./install.sh`](install.sh) at the repository root. The installer builds standalone templates with the full role instructions.

<details>
<summary><b>Just Codex? Want to bring in Claude, Gemini or Grok?</b></summary>

| Profile | Required CLIs | Reviewer alongside `codex-review` |
|---|---|---|
| `gpt-only` | Codex | `codex-review-high` |
| `gemini-gpt` | Antigravity (Gemini), Codex | `codex-review-high` |
| `claude` | Antigravity, Codex, Claude Code | `claude-review` |
| `grok` | Antigravity, Codex, Grok | `grok-review` |

Choose `gpt-only` for Codex alone. Switching to it preserves existing `.gemini` settings. Antigravity profiles can also [enable Hydrogen review](docs/USAGE.md#8-可选审查模板与项目维护).

Another Codex pane gives you fresh context. If the project requires a cross-provider review, a model from another provider must actually inspect the change.

</details>

### Give it a first job

Run `hc templates` in a fresh terminal and look for `codex-search`. Open your project in Herdr. Start `codex --no-daemon` to retain the coordinator ID, or launch `agy`. Try this prompt.

```text
Use codex-search to inspect this repo read-only. If I change one line today,
which checks must I run before committing? Cite the commands and source files.
Leave files untouched and hold off on running tests.
```

Compare the researcher’s output with the coordinator’s answer. Did it catch the project’s own rules? Keep your existing `AGENTS.md` or adapt the [firmware](examples/AGENTS.embedded.example.md) and [web](examples/AGENTS.webapp.example.md) examples.

## Which pane comes with you?

Caliper once got this one wrong.

You’re handing off a task. Two projects are running and the current coordinator ID is missing. All three child panes are live. Which ones belong in the summary?

| Pane | Parent | Working directory |
|---|---|---|
| `t9` | `t1` | An isolated copy in this repository |
| `t8` | `t1` | An isolated copy in another repository |
| `t7` | `other-project` | Unknown |

<details>
<summary><b>Round one · Show me the answer</b></summary>

Only **`t9`**. With no coordinator ID, the script needs a matching directory. `t8` is in a different repository. Nothing ties `t7` to this one.

The old implementation let `t7` slip through. Both [Bash](scripts/hc-handoff.sh) and [PowerShell](scripts/hc-handoff.ps1) now have to produce this line.

```text
- Active hc Child Panes: t9(worker:working)
```

</details>

<details>
<summary><b>Round two · The coordinator ID turns out to be <code>other-project</code>. Changed your mind?</b></summary>

Now it’s just **`t7`**. A known coordinator ID establishes parentage directly, even when the child’s directory is missing.

```text
- Active hc Child Panes: t7(worker:working)
```

Run `python tests/handoff.py` from the repository root. It feeds a simulated pane list to the actual handoff scripts and also checks 0, 15, 16 and 38 Git changes. You’ll need Git, Bash and Python 3. Windows also checks the PowerShell version. Use `python3` on Unix if needed.

[See the inputs and assertions](tests/handoff.py)

</details>

## Who makes the call?

The coordinator owns the result. Herdr runs panes, delivers messages, tracks status and waits for replies. Project rules and gaps in the evidence guide the decision to delegate.

```mermaid
flowchart LR
    A[Your task] --> B{Coordinator}
    B -->|Self-contained| C[Handle directly]
    B -->|Needs help| D[Choose roles]
    C --> E[Check results]
    D --> E
    E -->|Missing evidence| B
    E -->|Deliver| F[Changes and evidence]
```

<details>
<summary><b>Open the toolbox · Five roles to call on</b></summary>

| What’s missing? | Role | Typical templates |
|---|---|---|
| A list of callers | [Researcher](roles/researcher.md) | `codex-search` |
| A compatibility plan | [Architect](roles/architect.md) | `codex-arch` |
| A patch and focused tests | [Engineer](roles/engineer.md) | `codex-impl`, `codex-impl-high` |
| A second pair of eyes | [Reviewer](roles/reviewer.md) | `codex-review`, `codex-review-high` |
| Checks someone else can repeat | [Verifier](roles/verifier.md) | `codex-verify` |

Workers edit in place by default. Agree on file ownership before editing in parallel. `--whitelist` communicates scope. Pair it with `--isolate` to create a copy. `codex-verify` may write authorized build and temporary artifacts. Pick a read-only template for strictly read-only work.

[Delegation](skills/caliper/references/delegation.md) · [Context](skills/caliper/references/context.md) · [Steering](skills/caliper/references/collaboration.md) · [Verification](skills/caliper/references/verification.md) · [Engineering methods](skills/caliper/references/playbooks.md)

</details>

<details>
<summary><b>What if three models give three different answers?</b></summary>

Ask each for an input that could prove it wrong. Run the smallest check that distinguishes their answers. Remember `t7`? Changing one coordinator ID flipped the result.

Curious when collaboration pays off? Try the [12 engineering scenarios](benchmarks/cases.md) with [three comparison groups](benchmarks/README.md). Compare elapsed time, human interventions, missed defects and false positives.

</details>

## Follow the work in Herdr

The optional read-only sidebar shows the task, assignments, blocked panes and latest verification report. Jump to a pane or preview a file. `done` tells you a turn ended. For verification, check the reported commands and exit codes.

<details>
<summary><b>See the sidebar and turn it on</b></summary>

![Caliper in Herdr App with a pagination task on the left, team panes and the latest report on the right](docs/assets/herdr.png)

<sub>Cropped Herdr App screenshot with sample task, review and test data. Panes that haven’t reported their status show as unknown.</sub>

The UI starts disabled on a new installation. Run `./install.sh --install-herdr-ui` or `.\install.ps1 -InstallHerdrUI` at the repository root, then select the layout.

```bash
herdr-app do layout.switch --name caliper
```

Reporting requires Git and Python 3.8+. Terminal coordination works without the UI or reports. [Reporting and turning the UI off](docs/USAGE.md#9-herdr-只读协作摘要).

</details>

<details>
<summary><b>Upgrade, pin a release, disable Fast or uninstall</b></summary>

Re-running the installer reuses `.kit-config` preferences and preserves modified templates. Pass `-Reconfigure` or `--reconfigure` to choose again. Disabling Fast removes `-c service_tier=priority` from managed Codex templates. A personal `priority` setting can still apply.

Install the Codex-only profile from your checkout without prompts or a template Fast override.

```powershell
.\install.ps1 -Profile gpt-only -NonInteractive -DisableFast
```

```bash
./install.sh --profile gpt-only --yes --no-fast
```

Use the same reference for the installer and the downloaded package. This example pins the historical `v1.3.0` release, which predates the new templates.

```powershell
$installer = Invoke-RestMethod https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.ps1
& ([scriptblock]::Create($installer)) -Ref v1.3.0
```

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.sh | CALIPER_REF=v1.3.0 bash
```

If the UI is active, switch layouts before uninstalling. Run `.\install.ps1 -Uninstall` or `./install.sh --uninstall`. See [upgrades and removal](docs/USAGE.md#23-原地升级与卸载).

</details>

<details>
<summary><b>Missing sh.exe on Windows, or a message stuck in the input box?</b></summary>

Run `.\install.ps1 -FixPath` and restart Herdr to refresh PATH. Inspect the pane with `hc read <pane>` before retrying a message. Use `--no-spill` / `-NoSpill` to inline long messages for remote or read-only tasks.

Use `--guide` / `-Guide` to steer an active turn. Once it finishes, use `--wait` / `-Wait` to dispatch and wait for the next turn. See [permissions](docs/USAGE.md#2-安装切换与升级) and [dispatch examples](docs/USAGE.md#4-选择协作方式).

</details>

## On the back of the caliper

<img src="docs/assets/caliper.svg" alt="A terminal prompt between the jaws" width="64" align="left">

**Range**　From one typo to a bug hunt across several models.<br>
**Resolution**　One test case that changes the answer.<br>
**Calibration**　Replace “should be fixed” with “here’s how to reproduce it.”

[Contributing](CONTRIBUTING.md) · [Repository rules](AGENTS.md) · [Tests](tests/) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)
