<div align="center">

<a href="#卡尺的背面"><img src="docs/assets/wordmark.svg" width="224" height="60" alt="Caliper"></a>

**按需协作，凭证据交付。**

为 Herdr 打造的轻量级多模型软件开发协作工具包。<br>
一个主控就能开始，需要时再请其他窗口调研、开发、审查或验证。

[![CI](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml) [![Release](https://img.shields.io/github/v/release/kovarit/caliper?label=release&color=168673)](https://github.com/kovarit/caliper/releases) [![MIT](https://img.shields.io/badge/license-MIT-486575)](LICENSE)

**简体中文** · [English](README.en.md)

[快速开始](#快速开始) · [核心能力](#核心能力) · [角色分工](#工作原理与角色分工) · [协作面板](#协作状态面板) · [使用手册](docs/USAGE.md)

</div>

![协作示意。A 和 B 共用发送函数，只有 A 超时后可以重试。调研定位调用方，审查指出风险，开发把重试放在 A，验证时分别统计发送次数。](docs/assets/retry.svg)

**为什么要测 B？** 你只要求 A 超时后重试一次。若把重试写进共用的发送函数，B 也可能重复发请求。这个示例里，让两个模块各自的首次请求超时，验收时就有了两个可核对的数字——**A 共发 2 次，B 只发 1 次**。

## 核心能力

Herdr 负责启动终端、传递消息、跟踪状态和等待结果。Caliper 提供[主控协作指引](skills/caliper/SKILL.md)、[角色模板](herdr-templates/)和[辅助脚本](scripts/)，让主控能按项目规则分工，最后向你说明改了什么、怎么验证、还有哪些风险。

| 开发中遇到的问题 | 主控如何处理 |
|---|---|
| 只改一行拼写，也要开五个窗口吗？ | 可以直接改，按项目要求检查结果。 |
| 改公共接口，怕漏掉调用方 | 请调研窗口找出调用位置，让审查窗口独立核对兼容性。 |
| 开发到一半才知道 B 不能重发 | 把新约束发给正在工作的窗口，并把 B 的发送次数补进验收条件。 |
| 两个模块要同时修改 | 先分清文件归属，需要时为各自的修改创建隔离副本。 |
| 两个模型对结果意见相反 | 找出能区分两种结论的最小用例，运行后核对实际结果。 |
| 任务还没结束，需要换主控窗口 | 用交接脚本记录 Git 状态和能确认归属的活跃子窗。 |

## 快速开始

准备 **Herdr Core、`hc` 和 Codex CLI**。Windows 还需 `sh.exe`，可随 Git for Windows 安装。Bash 派工辅助脚本需要 Python 3。[环境要求](docs/USAGE.md#1-环境准备)

### 1. 安装

只用 Codex 就选 **`gpt-only`**。也可以按需接入 Gemini（Antigravity）、Claude Code 或 Grok。[选择安装档位](docs/USAGE.md#22-选择能力)

**Windows · PowerShell**

```powershell
irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
```

**macOS / Linux · Bash**

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh | bash
```

以上命令下载并执行远端 `main` 分支的安装脚本。要使用当前检出的版本，在完整仓库根目录运行 [`.\install.ps1`](install.ps1) 或 [`./install.sh`](install.sh)。

### 2. 启动主控

在 Herdr 中新开终端，进入你要处理的项目。运行 `hc templates`，确认列表中有 `codex-search`，再启动 Codex 并保留主控窗口 ID。

```bash
codex --no-daemon
```

使用 Antigravity 做主控时，改用 `agy`。项目已有的 `AGENTS.md` 可以直接沿用。

### 3. 试一次只读调研

把这段话发给主控。

```text
请用 codex-search 只读检查这个仓库。提交前必须跑哪些检查？
列出命令和依据的文件位置。没有明确规定的请标明，先别改文件或运行测试。
```

**成功时你会看到**一个调研子窗启动，主控随后返回检查命令和出处，或说明没有找到明确规定。挑一条对照仓库文件，就能核实答案。这一步只验证调研流程。[完整安装检查](docs/USAGE.md#3-验证安装与首次协作)

## 工作原理与角色分工

```mermaid
flowchart TD
    A[主控读取项目规则和任务要求] --> B{需要协作吗？}
    B -->|可以独立完成| C[直接处理]
    B -->|需要其他视角或并行工作| D[选择角色并传递约束]
    C --> E{结果符合验收条件吗？}
    D --> E
    E -->|需要补查或修正| B
    E -->|符合| F[交付改动与验证记录]
    E -->|条件不足| G[列出未验证项和原因]
```

五种角色按需选用。以上面的重试需求为例，每个角色可以回答一个具体问题。

| 角色 | 需要回答的问题 | 交付物 |
|---|---|---|
| [调研](roles/researcher.md) | 谁在调用发送函数？ | 调用位置和影响范围 |
| [架构](roles/architect.md) | 重试逻辑放在哪一层？ | 方案与兼容性约束 |
| [开发](roles/engineer.md) | 如何只让 A 重试？ | 代码改动和针对性测试 |
| [审查](roles/reviewer.md) | B 还有其他路径会触发重试吗？ | 触发条件与代码依据 |
| [验证](roles/verifier.md) | 首次超时后，两个模块各发了几次？ | 复现命令、实测次数和未覆盖场景 |

> 默认在原目录工作。`--whitelist` 只传达修改范围，搭配 `--isolate` 才会创建副本。`codex-verify` 可以写入获准的构建产物和临时文件。严格只读时请选择只读模板。[工作目录与交接](docs/USAGE.md#工作目录与交接)

## 协作状态面板

在 Herdr App 侧栏查看当前任务、窗口分工、阻塞和最近的验收记录。点击窗口可跳转到对应终端。`done` 表示本轮已结束，判断验证是否通过还要看命令、输出和退出码。

![Herdr App 左侧显示分页任务，右侧列出协作窗口及最近的验收报告](docs/assets/herdr.png)

<sub>Herdr App 实拍截图，任务与测试数据为演示内容。侧栏默认关闭，终端协作可独立使用。[启用侧栏与上报结果](docs/USAGE.md#9-herdr-只读协作摘要)</sub>

## 工程实践与验证

Caliper 曾在交接摘要中误收另一个项目的子窗。修复的关键在于，主控 ID 是否已知，会改变判断窗口归属的依据。

<details>
<summary><b>复现交接回归 · 同一组窗口，为什么答案从 t9 变成 t7？</b></summary>

测试中，`t9` 在本仓库的隔离副本里，`t8` 在另一仓库，`t7` 的工作目录未知，父窗口是 `other-project`。

| 输入 | 摘要应保留 | 判断依据 |
|---|---|---|
| 拿不到主控 ID | `t9` | 只有它的工作目录能确认属于本仓库 |
| 主控 ID 为 `other-project` | `t7` | 父窗口 ID 直接确认归属 |

准备 Git、Bash 和 Python 3，在仓库根目录运行下面的命令。Unix 可用 `python3`。

```bash
python tests/handoff.py
```

[回归测试](tests/handoff.py)用模拟窗口列表调用实际的 [Bash 脚本](scripts/hc-handoff.sh)，Windows 上还会检查 [PowerShell 脚本](scripts/hc-handoff.ps1)。

![两个 Herdr 终端分别运行交接回归和模板检查，退出码均为 0](docs/assets/checks.gif)

<sub>动图根据 Windows 上两次 `hc run` 的输出重排，其中一项为[模板检查](scripts/check_kit_integrity.py)。</sub>

</details>

想知道协作是否值得？用 [12 道工程题](benchmarks/cases.md)做[三组对照](benchmarks/README.md)，比较耗时、人工干预次数、漏报和误报。

## 文档与资源

| 你想做什么 | 从这里开始 |
|---|---|
| 管理安装 | [配置与固定版本](docs/USAGE.md#2-安装切换与升级) · [升级与卸载](docs/USAGE.md#23-原地升级与卸载) |
| 在自己的项目里试用 | [嵌入式示例](examples/AGENTS.embedded.example.md) · [Web 示例](examples/AGENTS.webapp.example.md) · [任务示例](docs/USAGE.md#7-直接给主控的任务示例) |
| 了解主控如何工作 | [分工](skills/caliper/references/delegation.md) · [传递上下文](skills/caliper/references/context.md) · [中途调整](skills/caliper/references/collaboration.md) · [验收](skills/caliper/references/verification.md) |
| 参与开发 | [贡献指南](CONTRIBUTING.md) · [仓库规则](AGENTS.md) · [回归测试](tests/) · [变更记录](CHANGELOG.md) · [MIT 许可证](LICENSE) |

## 卡尺的背面

<img src="docs/assets/caliper.svg" alt="两只量爪之间藏着终端提示符" width="64" align="left">

**量程**　从改一个拼写，到几个模型一起查一个 Bug。<br>
**最小分度**　一个能让结论改变的测试用例。<br>
**校准方法**　把「应该修好了」换成「你可以这样复现」。
