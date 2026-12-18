<div align="center">

# Caliper

**基于 Herdr 的轻量级多模型工程协作套件**

让模型分工、交叉审查，用实际构建和测试结果验证交付。

[![Sanitization Gate](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml)
[![Latest Release](https://img.shields.io/github/v/release/kovarit/caliper?style=flat&color=2ea44f&label=Release)](https://github.com/kovarit/caliper/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-0969da.svg?style=flat)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-555555.svg?style=flat)](#快速安装)

**简体中文** · [English](README.en.md) · [快速安装](#快速安装) · [安装后 3 步上手](#安装完立刻做这-3-步) · [协作架构](#协作流水线全景) · [真实示范](#真实协作长什么样) · [实战手册](docs/USAGE.md) · [变更记录](CHANGELOG.md)

</div>

---

在 Herdr 里，你只需把需求告诉主控模型。Caliper 提供[协作指南](skills/caliper/SKILL.md)、[角色模板](herdr-templates/)和[任务简报](skills/caliper/references/)，帮助主控按需分工、传递上下文、汇总结果，省去你在多个窗口之间反复转述需求的工夫。

## 什么时候值得多开一个窗口？

改一行报错文案，主控可以直接完成。遇到两个模块共用一段代码，独立检查就有了明确的目标。

> 给模块 A 加上超时重试，保持模块 B 的行为不变。

- **划清范围。** 主控先查两个模块的调用路径，找出共享逻辑。实现模型在任务范围内自主选择文件和方案，互不依赖的改动可以并行。
- **换个视角。** 在新的只读窗口里，审查模型沿着模块 B 的调用路径检查改动，确认一次超时会不会意外触发第二次请求。
- **验证结果。** 主控按项目要求重新构建、运行测试，报告退出码和未验证的部分。硬件长稳测试若还没跑，就明确标为 `UNVERIFIED`。

Herdr 负责窗口、消息和任务状态，任务进行中也能随时补充要求。Caliper 支持[单独使用 Codex 或组合多家模型](#4-套设备档位自动检测随时切换)。主控遵循项目已有的构建和审查要求，也可以在没有 `AGENTS.md` 的仓库中工作。

---

## 快速安装

> [!IMPORTANT]
> **试用本工作区的新能力**，请在包含这些改动的本地仓库根目录运行 `./install.sh`（macOS / Linux）或 `.\install.ps1`（Windows）。[角色定义](roles/)是职责说明的唯一来源，新版安装器需按档位将其填入[模板](herdr-templates/)的 `caliper-role` 标记处，生成完整的 Herdr 模板。请勿直接复制带标记的文件。安装后请核对 `codex-verify` 是否存在、模板正文是否已填入角色说明。若缺少该模板或仍有未展开的标记，请先核对本地安装器版本。下方免克隆命令从 `main` 安装，合入后才包含这些改动。

安装向导会自动探测本机已装 CLI（`hc` / `codex` / `agy` / `claude` / `grok`），推荐最匹配的协作档位，并可一键配置 **Herdr 侧栏动态标题** 与 **`hc` 最小放行规则**：

### Windows（PowerShell 5.1 / 7）

```powershell
irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
```

### macOS / Linux

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh | bash
```

> [!NOTE]
> **老用户一行零交互静默升级**：首次安装后会把你的档位、模型与集成偏好保存在 `~/.agents/skills/caliper/.kit-config`；日后随时重跑同一行命令即可**自动按上次配置无问答原地升级**（自动净空旧版 `references/` 与 `scripts/`、自动迁移旧名 `hc-multi-model-dev`），绝不改动你的 `~/.codex/config.toml` 或自定义模板。如需改配，传 `-Reconfigure` / `--reconfigure` 即可重新走向导。

<details>
<summary><b>高级安装选项</b>：锁定 Release 版本 / 一行切全 GPT / 关 Fast 省额 / 一键卸载</summary>

```powershell
# Windows：锁定指定 Release Tag 安装（支持分支、vX.Y.Z 标签或 Commit SHA）
$env:CALIPER_REF='v1.3.0'; irm https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.ps1 | iex

# Windows：一行免克隆直接切到全 GPT（gpt-only，自动清理互斥旧模板）
$env:CALIPER_PROFILE='gpt-only'; irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex

# Windows：本地克隆 + 非交互全配（加 -DisableFast 切回 Standard 省额）
git clone https://github.com/kovarit/caliper.git
cd caliper
.\install.ps1 -Profile gemini-gpt -NonInteractive -FixPath -SetupAgyTitle -SetupAgyAllowHc

# 一键干净卸载（仅清理 Caliper 托管文件，不碰 config.toml / PATH / 自定义模板）
.\install.ps1 -Uninstall
```

```bash
# macOS / Linux：锁定指定 Release Tag 安装
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.sh \
  | CALIPER_REF=v1.3.0 bash

# macOS / Linux：一行切全 GPT（加 CALIPER_FAST=0 切回 Standard 省额）
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh \
  | CALIPER_PROFILE=gpt-only bash -s -- --yes

# 一键干净卸载
./install.sh --uninstall
```

</details>

---

## 安装完立刻做这 3 步

### 第 1 步：查看 Herdr 可用模板

如果安装时开启了 `PATH` 修复、Antigravity 标题同步或白名单，请**先重启 Herdr（或新开终端）**，再执行：

```bash
hc templates
```

列出 `codex-impl`、`codex-review`、`codex-search` 等名称只说明 Herdr 能发现模板，无法证明主控已加载 Skill 或子窗已执行任务。

### 第 2 步：在 Herdr 中打开你的代码仓库，发第一句“验活口令”

先在 Herdr 里切到你的项目目录并启动主控会话：
- **Antigravity 用户**：正常打开项目里的 `agy` 主控会话；
- **纯 GPT (`gpt-only`) 用户**：务必带 `--no-daemon` 启动主控（`codex --no-daemon`），否则子命令会脱离 `$HC_TERMINAL_ID` 上下文。

然后直接复制发送下面这句话做首次验活：

```text
用 codex-search 扫一下本仓库的构建与测试命令并回报
```

查看 `codex-search` 子窗的实际输出，核对主控收到的命令及其来源文件。只读调研不会执行构建或测试。想在右侧查看子窗，可让主控执行 `herdr-app do terminal.keep --terminal <id> --place right`。

### 第 3 步：按需起草项目 `AGENTS.md`（可选）

在同一个主控会话里，按仓库类型复制发送一句（主控会先扫仓库并输出草案给你审核，不会擅自改代码）：

- **嵌入式仓库（MCU / RTOS / BSP / 固件）**：
  ```text
  按 caliper 的嵌入式模板，结合当前仓库生成一份 AGENTS.md（先出草案给我过目）
  ```
- **通用仓库（后端 / 前端 / 工具脚本）**：
  ```text
  按 caliper 的通用模板，结合当前仓库生成一份 AGENTS.md（先出草案给我过目）
  ```

> 想先看成品长什么样？可参考脱敏示例：[嵌入式示例](examples/AGENTS.embedded.example.md) · [Web/后端示例](examples/AGENTS.webapp.example.md)。

日常直接说明目标、约束和验收条件。需要换窗时，可运行 `scripts/hc-handoff.ps1` 或 `scripts/hc-handoff.sh` 生成交接快照。更多口令与分屏技巧见[实战手册](docs/USAGE.md)。

---

## 协作流水线全景

目标明确时，主控可以直接完成多文件改动并验证。遇到知识缺口、可并行的工作或需要独立判断的风险时，主控再[选择职责和工具](skills/caliper/references/delegation.md)，只传递[必要上下文](skills/caliper/references/context.md)，随依赖和证据变化[调整分工](skills/caliper/references/collaboration.md)。项目规定的审查和验收条件始终有效。

从[工程方法索引](skills/caliper/references/playbooks.md)按需加载诊断、影响分析、方案比较等方法。默认在原目录开发，并行写入时明确文件归属，需要独立副本时再用[隔离与回写](skills/caliper/references/playbooks.md#4-scoped-writes)。主控负责[核验最终集成结果](skills/caliper/references/verification.md)，同步相关文档并说明未验项。

[三组对照实验](benchmarks/README.md)用相同题面对比单模型、基线 Caliper（`ef52b23`）和新版候选。目前提供题目、核验步骤和空记录，尚无实测结论。

### 可选的只读协作摘要

首次安装默认关闭，升级沿用上次选择。通过 `-InstallHerdrUI` 或 `--install-herdr-ui` 启用后，切换到 `caliper` 布局。状态栏汇总当前主控的子窗，展开侧栏可看阻塞、分工和声明的文件范围。审查结论与验收退出码来自可选的 `hc-report.py` 主控报告（Git、Python 3.8+）。报告缺失不影响协作。任务控制、验证和交接仍走原有入口。详见[启用与上报](docs/USAGE.md#9-herdr-只读协作摘要)。

### 双层解耦：全局纯净骨架 x 项目薄配置

```text
[全局层 · 由本 Kit 安装 · 跨项目共享零污染]
├─ ~/.agents/skills/caliper/
│   ├─ SKILL.md                           # 核心协作骨架（严格 <= 120 行）
│   ├─ .kit-config / .kit-version         # 老用户零交互静默升级状态（-Reconfigure 重配）
│   ├─ scripts/                           # hc-spawn / hc-send / hc-handoff 辅助脚本
│   └─ references/                        # 按需加载的工程方法、任务简报与 AGENTS 模板
├─ Herdr 模板（Windows: %APPDATA%\herdr-core\templates | Unix: ~/.config/herdr-core/templates）
│   └─ 按本机已装 CLI 自动选装，切换档位自动清理旧模板
├─ Herdr 只读协作摘要（可选，-InstallHerdrUI / --install-herdr-ui）
│   └─ layouts/caliper.json + caliper-deck / caliper-status / caliper-links
└─ 主控自动触发与最小放行（可选）
    └─ Antigravity: settings.json 白名单/标题 | Codex >= 0.176.0: ~/.codex/AGENTS.md 触发块 + caliper.rules

        ▲ 运行时组合生效（项目规则 > 全局默认；项目坑永不反写污染全局）

[项目层 · 可选 AGENTS.md]
└─ 项目约束、构建与测试命令、风险与审查要求、文档同步映射
```

---

## 4 套设备档位（自动检测，随时切换）

档位决定可用模板。是否审查及风险分级遵循项目要求。下表以 Codex 实现为例，另开 Codex 窗口可获得新上下文，仍属同源。只有另一家厂商的模型实际审过本次改动，才算跨厂商复核。缺少项目要求的复核时，主控应明确报告缺口。

| 档位 ID | 本机已装 CLI | 同源审查 | 其他审查选项 | 主控集成（可选） |
|---|---|---|---|---|
| **`gemini-gpt`** *(默认推荐)* | Antigravity (Gemini) + Codex (GPT) | `codex-review` | `codex-review-high`（同源 `high`）/ 可选跨厂商 `agy-hydrogen-review` | Antigravity 侧栏动态标题 + `hc` 最小白名单 |
| **`claude`** *(三厂异构)* | Antigravity + Codex + Claude Code | `codex-review` | 跨厂商 `claude-review`（`plan` 只读） | 同上 |
| **`gpt-only`** *(纯 GPT)* | 仅 Codex (GPT) | `codex-review` | 独立新窗 `codex-review-high`（`high`，禁 `xhigh`） | Codex `execpolicy` 最小 `hc` 规则 + `~/.codex/AGENTS.md` 3 行自动触发块（适配 Codex `>= 0.176.0`，零 `.gemini` 残留） |
| **`grok`** *(可选兼容)* | Antigravity + Codex + Grok | `codex-review` | 跨厂商 `grok-review`（`low` 无记忆 `plan`） | Antigravity 侧栏标题 + `hc` 白名单 |

> [!IMPORTANT]
> **关于 Fast 模式与思考档位**：全部 `codex-*` 模板默认显式启用 Fast 模式（`-c service_tier=priority`），不改动 `~/.codex/config.toml`；需要省额时安装选择关闭（或加 `-DisableFast` / `--no-fast`）即可切回 Standard 档。所有模板均显式锁定沙箱与推理档位，**全线禁止隐式继承 `xhigh`**。

---

## 真实协作长什么样

沿用模块 A 的超时重试示例。主控发现 A 和 B 共用请求函数，决定只在 A 的调用处重试，并请只读审查者检查 B 的路径。交付说明可以这样写（结果为示例）：

> 已更新 `module_a.c`、`test_module_a.c` 和 `docs/retry.md`。模拟首次超时时，A 发出两次请求，B 仍只发一次。构建和单测退出码均为 0，18 项测试全部通过。硬件长稳测试尚未执行（`UNVERIFIED`）。

---

## 角色矩阵、仓库结构与内置门禁

<details>
<summary><b>Herdr 窗口角色与思考档位表</b></summary>

主控对交付负责。以下五种[专业职责](roles/)可按需组合，允许兼任时无需一职一窗。Codex 模板默认使用 `gpt-6.3-astra`。

| 职责 | 模板 | Codex 档位 | 工作范围 |
|---|---|---|---|
| 调研 | `codex-search` | `low` | 只读追踪调用方、影响范围和根因证据 |
| 架构 | `codex-arch` | `high` | 只读比较方案、接口约束与代价 |
| 实现 | `codex-impl` / `codex-impl-high` | `medium` / `high` | 实现改动、补测试并做针对性验证 |
| 审查 | `codex-review` / `codex-review-high` 或档位提供的其他模板 | `medium` / `high` | 在新上下文中只读检查实际改动，报告风险、证据和覆盖缺口 |
| 验证 | `codex-verify` | `medium` | 根据[验证简报](skills/caliper/references/brief-verifier.md)独立执行授权的构建、测试或检查 |

`codex-verify` 使用 `workspace-write`，仅允许写入获准的构建产物、缓存和临时测试文件。不得修改源码、测试、配置或 Git 状态，也不得修复失败或放宽断言。

</details>

<details>
<summary><b>完整仓库目录结构</b></summary>

```text
caliper/
├── VERSION                                  # 单一真相 SemVer 版本号（与 CHANGELOG / Git Tag 对齐）
├── CHANGELOG.md                             # Keep a Changelog 中英双语变更记录
├── CONTRIBUTING.md                          # 贡献规范与 PR 门禁清单
├── AGENTS.md                                # 本仓库自举协作与自动发版规范
├── README.md / README.en.md                 # 中英双语项目主页
├── install.ps1 / install.sh                 # 跨平台远程/本地双模引导安装向导（支持分支/Tag/SHA）
├── docs/USAGE.md                            # 完整实战使用教程、分屏技巧、档位选型与高频口令速查
├── skills/caliper/
│   ├── SKILL.md                             # 全局多模型协作骨架（严格 <= 120 行）
│   └── references/                          # 工程方法、协作指南、任务简报与 AGENTS.md 模板
├── roles/                                   # 五种专业职责的唯一来源
├── herdr-templates/                         # 安装器按档位填入角色说明的模板源文件
├── benchmarks/                              # 三组对照实验
├── herdr-ui/                                # 可选 Herdr 只读协作摘要（侧栏、状态栏、预览）
├── tests/                                   # 协作摘要与隔离安装回归
├── examples/                                # 脱敏 AGENTS.md 实战示例（嵌入式 / Web 后端）
├── scripts/
│   ├── hc-spawn.ps1 / hc-spawn.sh           # 启动子窗并校验首条消息回执
│   ├── hc-send.ps1 / hc-send.sh             # 新任务可用 --wait，运行中引导用 --guide
│   ├── hc-scope.py                          # 隔离施工副本、检查范围与回写
│   ├── hc-handoff.ps1 / hc-handoff.sh       # 实时采集 Git + hc 子窗生成 15 行交接快照（可选一键开新窗）
│   ├── hc-report.py                         # 主控按会话上报最近一次审查与验收摘要
│   ├── check_sanitize.py                    # 脱敏与防泄密门禁
│   ├── check_kit_integrity.py               # 零 BOM / 纯 ASCII .ps1 / 100755 .sh / 版本与模板防回归校验
│   └── check_release_version.py             # Conventional Commits 自动升版判别 & Release Notes 提取引擎
├── .githooks/                               # pre-commit / pre-push 本地自动门禁
└── .github/
    ├── ISSUE_TEMPLATE/                      # 结构化 Bug / 需求表单
    ├── PULL_REQUEST_TEMPLATE.md             # PR 门禁自查清单
    └── workflows/
        ├── sanitize-gate.yml                # 三平台（Ubuntu / macOS / Windows）CI 矩阵验证
        └── release.yml                      # 推送 vX.Y.Z 标签自动发布双语 GitHub Release
```

</details>

<details>
<summary><b>Fork 二次维护与内置自动化门禁</b></summary>

内置 [scripts/check_sanitize.py](scripts/check_sanitize.py)、[scripts/check_kit_integrity.py](scripts/check_kit_integrity.py) 与 [scripts/check_release_version.py](scripts/check_release_version.py)，在提交和推送前自动拦截个人路径、非系统盘路径、Token/私钥、私网地址、BOM/非 ASCII `.ps1`、丢失 `+x` 的 `.sh` 及版本不一致问题：

```bash
# 启用本地 pre-commit 与 pre-push 双钩子
git config core.hooksPath .githooks

# 可选：在本机创建被 .gitignore 忽略的个人/团队敏感词表（每行 1 词或 re:<正则>，永不入库）
# .sanitize-blocklist.local

# 手动跑全量门禁
python3 scripts/check_sanitize.py --all --check-git-author
python3 scripts/check_kit_integrity.py
python3 scripts/check_release_version.py
```

</details>

<details>
<summary><b>常见问题速查（Troubleshooting）</b></summary>

- **Windows 下 `hc run <template>` 报 `cannot start "sh": sh: not found on PATH`**：  
  安装向导第 4 步会自动从 `git` 位置探测 `Git\usr\bin\sh.exe` 并提示加入用户 `PATH`（或执行 `.\install.ps1 -FixPath`），更新后重启 Herdr 生效。
- **Windows 下 Codex 子窗启动或二次续发停在 `idle`（消息卡在输入框）**：  
  `hc-spawn` 和 `hc-send` 会将超过 300 字或含换行的消息写入简报。未确认启动时先用 `hc read` 检查窗口，避免重复发送。
- **施工目录** 默认沿用指定目录，两个施工模板都可以按任务自行选择文件。`--whitelist` 仅传递范围，需独立副本时显式加 `--isolate`（PowerShell `-Isolate -Whitelist`）。[隔离与回写](docs/USAGE.md)需要 Git 和 Python 3.8+。Bash 辅助脚本用 Python 3 解析回执。
- **正在工作的窗口** 用 `hc send --if working <窗口> "补充要求"` 或 `hc-send.sh --guide`（PowerShell `-Guide`）。新一轮需要等待时用 `hc send --wait`，多窗收集用 `hc wait --children all`。
- **Antigravity / `gpt-only` 调 `hc` 反复弹审批、侧栏只显示 `1 / 2 / 3`，或 Codex `>= 0.176.0` 未自动触发 `caliper`**：  
  重跑安装器加 `-Reconfigure`（或传 `-SetupAgyTitle -SetupAgyAllowHc` / `-SetupCodexAllowHc -SetupCodexAgents`），自动备份 `settings.json.bak` 并写入最小放行规则与 `~/.codex/AGENTS.md` 3 行受管触发块。
- **`gpt-only` 手动启动 Codex 主控找不到 `$HC_TERMINAL_ID`**：  
  在 Herdr 内启动 Codex 当主控时请带上 `--no-daemon`（`codex --no-daemon`）。

</details>

---

<div align="center">

欢迎通过 [Issue / PR](CONTRIBUTING.md) 参与改进 · [MIT License](LICENSE)

</div>
