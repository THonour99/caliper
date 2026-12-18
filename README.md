<div align="center">

# Caliper

**基于 Herdr 的轻量级多模型工程协作套件**

让模型分工、交叉审查，用实际构建和测试结果验证交付。

[![Sanitization Gate](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml)
[![Latest Release](https://img.shields.io/github/v/release/kovarit/caliper?style=flat&color=2ea44f&label=Release)](https://github.com/kovarit/caliper/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-0969da.svg?style=flat)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-555555.svg?style=flat)](#30-秒极速安装免-git-clone)

**简体中文** · [English](README.en.md) · [快速安装](#30-秒极速安装免-git-clone) · [安装后 3 步上手](#安装完立刻做这-3-步) · [协作架构](#协作流水线全景) · [真实示范](#真实协作长什么样) · [实战手册](docs/USAGE.md) · [变更记录](CHANGELOG.md)

</div>

---

在 Herdr 里，你只需把需求告诉主控模型。Caliper 提供[协作指南](skills/caliper/SKILL.md)、[角色模板](herdr-templates/)和[任务简报](skills/caliper/references/)，帮助主控按需分工、传递上下文、汇总结果，省去你在多个窗口之间反复转述需求的工夫。

## 什么时候值得多开一个窗口？

改一行报错文案，主控可以直接完成。遇到两个模块共用一段代码，独立检查就有了明确的目标。

> 给模块 A 加上超时重试，保持模块 B 的行为不变。

- **划清范围。** 主控先查两个模块的调用路径，找出共享逻辑。实现模型在任务范围内自主选择文件和方案，互不依赖的改动可以并行。
- **换个视角。** 在新的只读窗口里，审查模型沿着模块 B 的调用路径检查改动，确认一次超时会不会意外触发第二次请求。
- **验证结果。** 主控按项目要求重新构建、运行测试，报告退出码和未验证的部分。硬件长稳测试若还没跑，就明确标为 `UNVERIFIED`。

Herdr 负责窗口、消息和任务状态，任务进行中也能随时补充要求。Caliper 支持[单独使用 Codex 或组合多家模型](#4-套设备档位自动检测随时切换)。各项目的构建命令和审查要求留在各自的 `AGENTS.md` 中。

---

## 30 秒极速安装（免 `git clone`）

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

装完脚本直接关掉终端也没关系，按下面 3 步操作，**2 分钟内即可确认整套多模型链路真正跑通**：

### 第 1 步：重启 Herdr，并 3 秒自检模板是否生效

如果安装时开启了 `PATH` 修复、Antigravity 标题同步或白名单，请**先重启 Herdr（或新开终端）**，再执行：

```bash
hc templates
```

只要输出里能看到 `codex-impl`、`codex-review`、`codex-search` 等模板，就说明全局 Skill 和 Herdr 模板已正确就位。

### 第 2 步：在 Herdr 中打开你的代码仓库，发第一句“验活口令”

先在 Herdr 里切到你的项目目录并启动主控会话：
- **Antigravity 用户**：正常打开项目里的 `agy` 主控会话；
- **纯 GPT (`gpt-only`) 用户**：务必带 `--no-daemon` 启动主控（`codex --no-daemon`），否则子命令会脱离 `$HC_TERMINAL_ID` 上下文。

然后直接复制发送下面这句话做首次验活：

```text
用 codex-search 扫一下本仓库的构建与测试命令并回报
```

**预期效果**：Herdr 左侧栏会在当前主对话下方自动挂出一个 `codex-search` 子会话，跑完后自动把结果回传给主控并关闭子窗。（如果你想在右侧分屏实时盯子窗输出，可让主控执行 `herdr-app do terminal.keep --terminal <id> --place right`。）

### 第 3 步：为当前仓库生成项目 `AGENTS.md`，正式开工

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

`AGENTS.md` 确认落盘后，日常开发按任务体量直接一句话驱动即可：
- **1~2 行小改 / 纯问答**：直接问主控窗，零多余开窗；
- **多文件功能开发 / 重构**：`按 caliper 多模型流程推进：<你的需求>`；
- **0->1 重大接口冻结前**：加一句 `先用 codex-arch 3 问挑刺再施工`；
- **长会话上下文快满**：运行 `scripts/hc-handoff.ps1`（或 `.sh`）一键生成 15 行交接快照，无缝切新窗。

> 更多分屏技巧、思考档位省额口诀与 10 条高频口令，见 **[完整实战手册 docs/USAGE.md](docs/USAGE.md)**。

---

## 协作流水线全景

```mermaid
flowchart TD
    L["主控明确目标，读取项目规则"] --> R{"评估改动范围和风险"}
    L <-->|"按需调研或评估架构"| S["codex-search / codex-arch"]
    R -->|"极小且低风险"| T["主控直接修改"]
    R -->|"常规"| I["codex-impl · medium"]
    R -->|"高风险"| H["codex-impl-high · high"]
    I --> A["codex-review 独立只读审查"]
    H --> B["按项目要求和模型配置独立复核"]
    T --> G["主控运行构建和测试"]
    A --> G
    B --> G
    G --> D["同步相关文档，汇报结果和未验证项"]
```

### 可选的只读协作摘要

首次安装默认关闭，升级沿用上次选择。通过 `-InstallHerdrUI` 或 `--install-herdr-ui` 启用后，切换到 `caliper` 布局。状态栏汇总当前主控的子窗，展开侧栏可看阻塞、分工和声明的文件范围。审查结论与验收退出码来自可选的 `hc-report.py` 主控报告（Git、Python 3.8+）。报告缺失不影响协作。任务控制、验证和交接仍走原有入口。详见[启用与上报](docs/USAGE.md#9-herdr-只读协作摘要)。

### 双层解耦：全局纯净骨架 x 项目薄配置

```text
[全局层 · 由本 Kit 安装 · 跨项目共享零污染]
├─ ~/.agents/skills/caliper/
│   ├─ SKILL.md                           # 核心协作骨架（严格 <= 120 行）
│   ├─ .kit-config / .kit-version         # 老用户零交互静默升级状态（-Reconfigure 重配）
│   ├─ scripts/                           # hc-spawn / hc-send / hc-handoff 辅助脚本
│   └─ references/                        # playbooks 路由与原则 + 施工/审查/Arena/诊断简报 + AGENTS 模板
├─ Herdr 模板（Windows: %APPDATA%\herdr-core\templates | Unix: ~/.config/herdr-core/templates）
│   └─ 按本机已装 CLI 自动选装，切换档位自动清理旧模板
├─ Herdr 只读协作摘要（可选，-InstallHerdrUI / --install-herdr-ui）
│   └─ layouts/caliper.json + caliper-deck / caliper-status / caliper-links
└─ 主控自动触发与最小放行（可选）
    └─ Antigravity: settings.json 白名单/标题 | Codex >= 0.176.0: ~/.codex/AGENTS.md 触发块 + caliper.rules

        ▲ 运行时组合生效（项目规则 > 全局默认；项目坑永不反写污染全局）

[项目层 · 每个仓库根目录仅需 1 份约 30 行 AGENTS.md]
└─ (1) 硬红线 <= 15 条  (2) 客观构建/测试门禁  (3) 高危路径清单  (4) 代码->活文档同步映射
```

---

## 4 套设备档位（自动检测，随时切换）

无论本机只有 GPT，还是 Gemini + GPT，或是三厂全齐，向导都会只安装有效模板：

| 档位 ID | 本机已装 CLI | 常规净室审查 | 高危净室审查（自动适配） | 主控免审集成（可选） |
|---|---|---|---|---|
| **`gemini-gpt`** *(默认推荐)* | Antigravity (Gemini) + Codex (GPT) | `codex-review` | `codex-review-high`（`high`）+ 主控复核 / 可选 `agy-hydrogen-review` | Antigravity 侧栏动态标题 + `hc` 最小白名单 |
| **`claude`** *(三厂异构)* | Antigravity + Codex + Claude Code | `codex-review` | 跨厂商 `claude-review`（`plan` 只读） | 同上 |
| **`gpt-only`** *(纯 GPT)* | 仅 Codex (GPT) | `codex-review` | 独立新窗 `codex-review-high`（`high`，禁 `xhigh`） | Codex `execpolicy` 最小 `hc` 规则 + `~/.codex/AGENTS.md` 3 行自动触发块（适配 Codex `>= 0.176.0`，零 `.gemini` 残留） |
| **`grok`** *(可选兼容)* | Antigravity + Codex + Grok | `codex-review` | 跨厂商 `grok-review`（`low` 无记忆 `plan`，约 2~3min） | Antigravity 侧栏标题 + `hc` 白名单 |

> [!IMPORTANT]
> **关于 Fast 模式与思考档位**：全部 `codex-*` 模板默认显式启用 Fast 模式（`-c service_tier=priority`），不改动 `~/.codex/config.toml`；需要省额时安装选择关闭（或加 `-DisableFast` / `--no-fast`）即可切回 Standard 档。所有模板均显式锁定沙箱与推理档位，**全线禁止隐式继承 `xhigh`**。

---

## 真实协作长什么样

这个例子里，施工窗口修改两个文件，主控另行更新文档。耗时和测试结果均为示例。

```text
> 你：按 caliper 多模型流程，给模块 A 补齐超时重试，别影响模块 B。

[主控窗]
  1. 预检  hc-spawn 启动 codex-search 核对模块 A 调用链与爆炸半径（15s，用完即关）
  2. 施工  hc-spawn 启动 codex-impl（白名单仅限 module_a.c / test_module_a.c）
  3. 审查  新开只读 codex-review 扫 git diff -> 报 1 处 P1 重入边界隐患 -> 回修复验 APPROVE
  4. 终验  主控现场重跑全量构建 + 单元测试 -> Exit 0，并同轮更新 docs/retry.md

[交付摘要 · 强制 4 项]
  - 修改文件：module_a.c (+28/-6), test_module_a.c (+42/-0), docs/retry.md (+5/-1)
  - 实跑结果：build EXIT 0 (0E/0W) | unit-test 18/18 PASS
  - 遗留风险：硬件长稳压测标注 UNVERIFIED（待上板复测）
  - 文档同步：已同轮同步 docs/retry.md，等待确认提交
```

---

## 角色矩阵、仓库结构与内置门禁

<details>
<summary><b>Herdr 窗口角色与思考档位表</b></summary>

| 窗口角色 | 生命周期 | 模板 | 默认模型与档位 | 核心职责 |
|---|---|---|---|---|
| **主控与门禁** | 常驻（1 个） | Antigravity / Codex 主窗 | 调度 `low` · 常规 `medium` · 架构 `high`（禁 `xhigh`） | 明确范围、分配任务、验证结果、审阅文档，获授权后提交 |
| **并行只读调研** | 一次性 | `codex-search` | `gpt-6.3-astra`（`low` · 只读） | 扫库、爆炸半径预查、根因诊断，只回传精炼摘要 |
| **0->1 架构挑刺** | 一次性 | `codex-arch` | `gpt-6.3-astra`（`high` · 只读） | 仅不可逆接口冻结前启用，1 轮只问 3 点（硬伤 / 可砍设计 / 扩展锁死） |
| **主力施工** | 按任务（可并行 2~3 窗） | `codex-impl` / `codex-impl-high` | `gpt-6.3-astra`（80% `medium` · 20% `high`） | 按任务范围改代码、补测试并自行验证，并行时由主控协调共享文件 |
| **净室只读审查** | 一次性 | `codex-review` / 高危模板 | 常规 `medium` · 高危 `high`（**禁 `xhigh`**） | 干净上下文扫 `git diff`，仅报有实证 `P0/P1`，收完即 `hc kill && hc rm` |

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
│   └── references/
│       ├── playbooks.md                     # 任务类型 Playbook 路由 + 核心原则（先审前提/先减后加/端到端实证/单变量爬山）
│       ├── brief-implementer.md             # 施工简报（含 Bug 复现、先减后加、单变量爬山与端到端实证）
│       ├── brief-reviewer.md                # 净室 P0/P1 + Deslop 去噪审查 + 0->1 挑刺 + 双窗 Arena 盲测 PK 简报
│       ├── brief-diagnostics-and-handoff.md # 只读根因诊断、爆炸半径预查与 15 行换窗交接快照
│       ├── embedded-agents-template.md      # 嵌入式项目 AGENTS.md 起步模板
│       └── ledger-and-agents-template.md    # 通用项目 AGENTS.md 与台账模板
├── herdr-templates/                         # 9 套标准 Herdr 模板（向导按设备自动选装）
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
