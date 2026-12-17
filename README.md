<div align="center">

# Caliper

**面向 Herdr (`hc`) 的轻量级多模型工程协作套件——用卡尺般的客观基线、并行施工、净室审查与实跑门禁约束 AI 交付**

[![Sanitization Gate](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml)
[![Latest Release](https://img.shields.io/github/v/release/kovarit/caliper?style=flat&color=2ea44f&label=Release)](https://github.com/kovarit/caliper/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-0969da.svg?style=flat)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-555555.svg?style=flat)](#30-秒极速安装免-git-clone)

**简体中文** · [English](README.en.md) · [快速安装](#30-秒极速安装免-git-clone) · [安装后 3 步上手](#安装完立刻做这-3-步) · [协作架构](#协作流水线全景) · [真实示范](#真实协作长什么样) · [实战手册](docs/USAGE.md) · [变更记录](CHANGELOG.md)

</div>

---

> [!TIP]
> **一句话定位**：将**「主控定契约 -> 并行施工 -> 净室只读审查 -> 实跑门禁 -> 文档同轮同步」**打包为跨平台命令行套件与 Herdr 模板。无论本机是 **Antigravity + Codex + Claude** 还是 **纯 GPT (`gpt-only`)**，一行命令即可自动适配，且**全局骨架与项目规则严格隔离，跨项目复用零污染**。

---

## 裸用多模型 vs 使用 Caliper

AI 协作最常见的事故不是写不出代码，而是**“看起来完工了，实测一跑就炸”**。Caliper 把 6 类高频翻车点逐一做成了硬护栏：

| 裸用多模型时的常见痛点 | 使用 Caliper 之后 |
|---|---|
| **口头宣称完工**，或误把旧构建日志当本次验证 | **客观实证门禁**：主控窗必须现场重跑构建/单测并核对退出码，未执行项强制标注 `UNVERIFIED` |
| **同上下文自审**，写完代码顺着自己思路一路放行 | **一次性净室只读审查**：新开干净只读窗扫 `git diff`，仅报带 `file:line` 实证的 `P0/P1`，收完即销毁 |
| **Windows 粘长提示词吞回车**，子窗卡在 `idle` 干等 | **`hc-spawn` / `hc-send` 自动防卡死**：超 300 字或含换行自动落盘成简报文件 + 3 步 `hc keys enter` 兜底 + `[STUCK]` 退出码 `10` |
| **审查误开 `xhigh` 卡死、额度失控** | **80/20 风险分级 + 显式锁档**：极小改动免审、日常 `medium`、高危跨厂/升档，全线禁用 `xhigh` |
| **提示词越攒越胖、A 项目坑污染 B 项目** | **双层解耦 + 有界自纠正**：全局 `SKILL.md <= 120` 行硬上限，项目独有规则只留各自仓库约 30 行 `AGENTS.md` |
| **长会话换窗断档、文档永远落后代码** | **`hc-handoff` 15 行交接快照 + 同轮文档映射**：实时采集 Git 与活跃子窗，命中代码路径同轮更新活文档 |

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
flowchart LR
    U["用户需求"] --> L["主控窗 (Coordinator)\nPlaybook 路由 · 4 大原则 · 定契约"]

    L -->|"同厂轻量只读"| N["宿主原生 Subagent / rg\n零终端开销"]
    L -->|"跨厂调研 / 爆炸半径"| S["codex-search\n只读 · low · 用完即关"]
    L -->|"0->1 挑刺 / 双窗 Arena"| A["codex-arch / 双窗 PK\n只读 · high · 用完即关"]
    L -->|"hc-spawn (.git/caliper-briefs)\ncaliper.* 标签 + hc wait --children all"| I["codex-impl / high\n白名单并行施工 · 自闭环编译"]

    N --> L
    S --> L
    A --> L
    I --> R{"80/20 风险分级\n含 git add -N 新文件"}

    R -->|"极小 1~2 行"| G["主控现场实跑构建与单测\n(Prove It Works)"]
    R -->|"常规改动"| R1["codex-review\n净室只读 · medium · P0/P1 + Deslop"]
    R -->|"高危路径"| R2["异构 / 高档净室审\nclaude / hydrogen / codex-high"]

    R1 --> G
    R2 --> G
    G --> D["文档同轮同步 + 4 项交付摘要\nhc-handoff 15 行接力 · 重复 UNVERIFIED 升维"]

    I -.->|"Herdr 子窗与角色标签"| UI["可选只读摘要\n状态栏与折叠侧栏"]
    D -.->|"主控上报的审查与验收记录"| UI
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

在 Herdr 中对主控窗发出一句话，整条流水线自动闭环运转：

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
| **主控与门禁** | 常驻（1 个） | Antigravity / Codex 主窗 | 调度 `low` · 常规 `medium` · 架构 `high`（禁 `xhigh`） | 定契约、拆白名单派单、现场终验门禁、文档审批与唯一 Git 提交 |
| **并行只读调研** | 一次性 | `codex-search` | `gpt-6.3-astra`（`low` · 只读） | 扫库、爆炸半径预查、根因诊断，只回传精炼摘要 |
| **0->1 架构挑刺** | 一次性 | `codex-arch` | `gpt-6.3-astra`（`high` · 只读） | 仅不可逆接口冻结前启用，1 轮只问 3 点（硬伤 / 可砍设计 / 扩展锁死） |
| **主力施工** | 按任务（可并行 2~3 窗） | `codex-impl` / `codex-impl-high` | `gpt-6.3-astra`（80% `medium` · 20% `high`） | 白名单写代码、补测试、自闭环编测；遇阻即停，禁碰共享构建文件 |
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
│   ├── hc-spawn.ps1 / hc-spawn.sh           # 拉起子窗：超 300 字/多行自动落盘 + 3 次梯度补发 Enter 防卡死
│   ├── hc-send.ps1 / hc-send.sh             # 多轮续发：自动落盘 + turn 感知回车自愈 + --wait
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
  首次开窗用 `scripts/hc-spawn.ps1`（或 `.sh`），二次续发用 `scripts/hc-send.ps1`（或 `.sh`）；超 300 字或含换行自动落盘成简报文件，并带 3 次梯度 `hc keys enter` 兜底与退出码 `10`（`[STUCK]`）。
- **Antigravity / `gpt-only` 调 `hc` 反复弹审批、侧栏只显示 `1 / 2 / 3`，或 Codex `>= 0.176.0` 未自动触发 `caliper`**：  
  重跑安装器加 `-Reconfigure`（或传 `-SetupAgyTitle -SetupAgyAllowHc` / `-SetupCodexAllowHc -SetupCodexAgents`），自动备份 `settings.json.bak` 并写入最小放行规则与 `~/.codex/AGENTS.md` 3 行受管触发块。
- **`gpt-only` 手动启动 Codex 主控找不到 `$HC_TERMINAL_ID`**：  
  在 Herdr 内启动 Codex 当主控时请带上 `--no-daemon`（`codex --no-daemon`）。

</details>

---

<div align="center">

欢迎通过 [Issue / PR](CONTRIBUTING.md) 参与改进 · [MIT License](LICENSE)

</div>
