<div align="center">

<a href="#卡尺的背面"><img src="docs/assets/wordmark.svg" width="224" height="60" alt="Caliper"></a>

在 Herdr 里，找几个模型一起修一个 Bug。

[![CI](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml) [![Release](https://img.shields.io/github/v/release/kovarit/caliper?label=release&color=168673)](https://github.com/kovarit/caliper/releases) [![MIT](https://img.shields.io/badge/license-MIT-486575)](LICENSE)

**简体中文** · [English](README.en.md)　｜　[快速安装](#快速安装) · [猜一猜](#谁跟你去下一个窗口) · [看看界面](#在-herdr-里看进度) · [使用手册](docs/USAGE.md)

</div>

![两个 Herdr 终端并行检查交接脚本与模板。模板先通过，交接测试随后通过，退出码均为 0。](docs/assets/checks.gif)

[交接回归](tests/handoff.py)和[模板检查](scripts/check_kit_integrity.py)都通过了，退出码均为 `0`。

<sub>动图根据 Windows 上两个 `hc run` 终端的输出重排。交接测试使用模拟窗口列表。</sub>

## 改一行代码，需要叫来五个模型吗？

不用。一个 Codex 就能开始。

Caliper 给 Herdr 里的主控提供一套[协作指引](skills/caliper/SKILL.md)和[角色模板](herdr-templates/)。改个拼写，主控直接做。动到两个模块共用的接口，就值得让一个窗口查旧调用方，另一个窗口检查兼容性。

> **你**　给模块 A 加一次超时重试。
>
> **调研**　A 和 B 共用一个发送函数。改这里，B 也会重试。
>
> **你**　等等，B 连一次都不能多发。
>
> **主控**　我把这条要求补给正在改代码的窗口。验收时分别数 A 和 B 的请求次数。

这段对话演示了[运行中引导](docs/USAGE.md#4-选择协作方式)。补充指令沿用当前任务。交付时还得检查，超时后 A 发了两次，B 仍然只发一次。

## 快速安装

准备好 **Herdr Core、`hc` 和 Codex CLI**。Windows 还需 `sh.exe`，可随 Git for Windows 安装。[查看环境要求](docs/USAGE.md#1-环境准备)。

**Windows · PowerShell**

```powershell
irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
```

**macOS / Linux · Bash**

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh | bash
```

在线安装读取远端 `main`。要体验当前检出的版本，在完整仓库根目录运行 [`.\install.ps1`](install.ps1) 或 [`./install.sh`](install.sh)。安装器会将角色说明写入独立模板。

<details>
<summary><b>只有 Codex 怎么选？能加 Claude、Gemini 或 Grok 吗？</b></summary>

| 档位 | 准备这些 CLI | 除 `codex-review` 外的审查模板 |
|---|---|---|
| `gpt-only` | Codex | `codex-review-high` |
| `gemini-gpt` | Antigravity（Gemini）、Codex | `codex-review-high` |
| `claude` | Antigravity、Codex、Claude Code | `claude-review` |
| `grok` | Antigravity、Codex、Grok | `grok-review` |

只用 Codex 就选 `gpt-only`。换到这个档位会保留已有的 `.gemini` 配置。使用 Antigravity 的档位还可[选装 Hydrogen 审查](docs/USAGE.md#8-可选审查模板与项目维护)。

单独开一个 Codex 窗口可以获得新上下文。项目要求跨厂商复核时，需要另一家厂商的模型实际读过这次改动。

</details>

### 给它第一份活

在新终端运行 `hc templates`，确认能找到 `codex-search`。在 Herdr 里进入你的项目，用 `codex --no-daemon` 保留主控窗口 ID，或启动 `agy`。把下面这段发给主控。

```text
用 codex-search 只读查一下这个仓库。假如我今天只改一行代码，
提交前最少要跑哪些检查？给出命令和依据的文件位置。先别改文件或运行测试。
```

对照调研窗口和主控给出的文件位置，看看它有没有漏掉项目自己的规则。已有 `AGENTS.md` 可以直接沿用，也可以参考[嵌入式](examples/AGENTS.embedded.example.md)和 [Web](examples/AGENTS.webapp.example.md) 示例。

## 谁跟你去下一个窗口？

这道题，Caliper 自己也答错过。

你准备交接工作。两个项目都在跑，主控 ID 暂时拿不到。下面三个子窗都还活着，摘要里应该留下谁？

| 窗口 | 父窗口 | 工作目录 |
|---|---|---|
| `t9` | `t1` | 本仓库的隔离副本 |
| `t8` | `t1` | 另一个仓库的隔离副本 |
| `t7` | `other-project` | 未知 |

<details>
<summary><b>第一轮 · 我猜好了，揭晓答案</b></summary>

只有 **`t9`**。缺少主控 ID 时，需要根据工作目录确认归属。`t8` 走错了仓库，`t7` 没带能确认归属的线索。

旧版就栽在 `t7` 身上。修复后，[Bash](scripts/hc-handoff.sh) 和 [PowerShell](scripts/hc-handoff.ps1) 都必须生成这一行。

```text
- Active hc Child Panes: t9(worker:working)
```

</details>

<details>
<summary><b>第二轮 · 找到了主控 ID，恰好是 <code>other-project</code>。改答案吗？</b></summary>

现在只留 **`t7`**。知道主控 ID 后，脚本直接核对直属关系。即使目录未知，也能认出自己的子窗。

```text
- Active hc Child Panes: t7(worker:working)
```

在仓库根目录运行 `python tests/handoff.py` 即可复现。测试用模拟窗口列表调用实际交接脚本，还覆盖了 0、15、16、38 条 Git 变更。需要 Git、Bash 和 Python 3。Windows 同时检查 PowerShell 版，Unix 可用 `python3`。

[查看测试的输入和断言](tests/handoff.py)

</details>

## 谁来拍板？

主控负责把任务带到终点。Herdr 管理窗口、消息、状态和等待。每次要不要分工、分给谁，取决于项目要求和当前缺的证据。

```mermaid
flowchart LR
    A[你的任务] --> B{主控判断}
    B -->|可以独立完成| C[直接处理]
    B -->|需要协作| D[按需选择角色]
    C --> E[核对结果]
    D --> E
    E -->|证据有缺口| B
    E -->|交付| F[改动与验证记录]
```

<details>
<summary><b>打开工具箱 · 五种职责，按需选用</b></summary>

| 这次缺什么 | 角色 | 常用模板 |
|---|---|---|
| 谁还在调用这个函数 | [调研](roles/researcher.md) | `codex-search` |
| 新接口怎样兼容旧项目 | [架构](roles/architect.md) | `codex-arch` |
| 实现和针对性测试 | [开发](roles/engineer.md) | `codex-impl`、`codex-impl-high` |
| 另一双眼睛找漏网之鱼 | [审查](roles/reviewer.md) | `codex-review`、`codex-review-high` |
| 能复跑的验收结果 | [验证](roles/verifier.md) | `codex-verify` |

默认原目录施工，并行写入先分清文件归属。`--whitelist` 约定修改范围，搭配 `--isolate` 才创建副本。`codex-verify` 允许写入获准的构建产物与临时文件，严格只读时请使用只读模板。

[如何分工](skills/caliper/references/delegation.md) · [传递上下文](skills/caliper/references/context.md) · [中途调整](skills/caliper/references/collaboration.md) · [如何验收](skills/caliper/references/verification.md) · [工程方法](skills/caliper/references/playbooks.md)

</details>

<details>
<summary><b>如果三个模型给了三个答案呢？</b></summary>

让它们各自给出能推翻自己结论的输入，然后跑最小的区分用例。上面的 `t7` 就是个例子。只改一个主控 ID，正确答案就变了。

如果还想知道协作是否值得，这里有 [12 道工程题](benchmarks/cases.md)和[三组对照方法](benchmarks/README.md)。耗时、干预次数、漏报与误报都可以放到一起比较。

</details>

## 在 Herdr 里看进度

可选的只读侧栏显示当前任务、子窗分工、阻塞和最近一次验收记录。可以跳到窗口，也能预览文件。看到 `done` 只说明这一轮结束了，验证结果要看主控上报的命令与退出码。

<details>
<summary><b>看看侧栏长什么样，顺便打开它</b></summary>

![Herdr App 中的 Caliper 侧栏，左侧终端展示分页任务，右侧列出协作窗口和最近报告](docs/assets/herdr.png)

<sub>Herdr App 实拍截取。分页任务、审查和测试数字均为演示数据。窗口没有上报状态时显示「未知」。</sub>

首次安装默认关闭 UI。要启用，在仓库根目录运行 `./install.sh --install-herdr-ui` 或 `.\install.ps1 -InstallHerdrUI`，再切换布局。

```bash
herdr-app do layout.switch --name caliper
```

上报摘要需要 Git 和 Python 3.8+。未启用界面或未上报时，终端协作照常工作。[查看上报与关闭方式](docs/USAGE.md#9-herdr-只读协作摘要)。

</details>

<details>
<summary><b>升级、固定版本、关闭 Fast 或卸载</b></summary>

重跑安装器会沿用 `.kit-config` 的选择，并保留修改过的同名模板。传入 `-Reconfigure` 或 `--reconfigure` 可重新选择。关闭 Fast 只移除受管 Codex 模板的 `-c service_tier=priority`，个人配置中的 `priority` 仍可能生效。

从本地仓库非交互安装纯 Codex 档位并关闭模板 Fast 参数。

```powershell
.\install.ps1 -Profile gpt-only -NonInteractive -DisableFast
```

```bash
./install.sh --profile gpt-only --yes --no-fast
```

固定版本时，安装器和下载包使用同一引用。下面演示历史版本 `v1.3.0`，其中没有后来新增的模板。

```powershell
$installer = Invoke-RestMethod https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.ps1
& ([scriptblock]::Create($installer)) -Ref v1.3.0
```

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.sh | CALIPER_REF=v1.3.0 bash
```

卸载前如已启用 UI，先切回其他布局。运行 `.\install.ps1 -Uninstall` 或 `./install.sh --uninstall`。详见[升级与卸载](docs/USAGE.md#23-原地升级与卸载)。

</details>

<details>
<summary><b>Windows 找不到 sh.exe，或消息卡在输入框里？</b></summary>

运行 `.\install.ps1 -FixPath` 后重启 Herdr 以更新 PATH。消息未确认时先用 `hc read <窗口>` 看现场，避免重复派发。只读任务或远端窗口可用 `--no-spill` / `-NoSpill` 内联长消息。

运行中用 `--guide` / `-Guide` 引导，上一轮结束后用 `--wait` / `-Wait` 派发并等待下一轮。详见[安装与权限选项](docs/USAGE.md#2-安装切换与升级)和[派工示例](docs/USAGE.md#4-选择协作方式)。

</details>

## 卡尺的背面

<img src="docs/assets/caliper.svg" alt="两只量爪之间藏着终端提示符" width="64" align="left">

**量程**　从改一个拼写，到几个模型一起查一个 Bug。<br>
**最小分度**　一个能让结论改变的测试用例。<br>
**校准方法**　把「应该修好了」换成「你可以这样复现」。

[贡献指南](CONTRIBUTING.md) · [仓库规则](AGENTS.md) · [回归测试](tests/) · [变更记录](CHANGELOG.md) · [MIT 许可证](LICENSE)
