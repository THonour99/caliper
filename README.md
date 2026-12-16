# Herdr Multi-Model Dev Kit

[![Sanitization Gate](https://github.com/THonour99/herdr-multi-model-kit/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/THonour99/herdr-multi-model-kit/actions/workflows/sanitize-gate.yml)
[![Latest Release](https://img.shields.io/github/v/release/THonour99/herdr-multi-model-kit?color=brightgreen)](https://github.com/THonour99/herdr-multi-model-kit/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey.svg)](#快速安装一行命令免-clone)

**简体中文** | [English](README.en.md) · [变更记录 (Changelog)](CHANGELOG.md) · [贡献指南 (Contributing)](CONTRIBUTING.md)

一套面向 **Herdr APP (`hc`)** 的轻量级多模型工程协作工具包，将 **全局纯净协作骨架、按设备自适配的 Herdr 模板、净室只读审查、客观实证门禁、文档同轮同步、有界自纠正** 打包为开箱即用的工程标准。

> 适用于嵌入式固件（MCU / RTOS / BSP）、后端、前端及多语言工程仓库；**项目规则与全局骨架严格隔离，跨项目复用零污染**。  
> 📖 **完整实战手册**：[docs/USAGE.md](docs/USAGE.md)（前置准备、一键切档/全 GPT 指南、分屏控制、思考档位选型与高频口令速查）

---

## 为什么需要这套 Kit？

AI 辅助开发中最常见的 5 类失控，在本工具包中都有对应工程防线：

1. **防“虚假完工”**：不采信任何模型口头宣称“搞好了”，也**禁止引用磁盘历史构建日志（如旧 `.build_log.htm`）代替本次实跑验证**；主控窗必须现场重跑构建/单测并核对退出码，未执行项强制标注 `UNVERIFIED`。
2. **防“代码/测试膨胀与风格跑偏”**：施工前强制先读相邻/样板文件对齐项目风格，严守最小 Diff 与克制测试（只测核心路径与真实边界）；明显过度抽象、凑数单测或大面积偏离项目风格按 `P1` 拦截，主控窗结合 `git diff --stat` 兜底。
3. **防“审代码过度内耗”**：80/20 风险分级（极小改动免审 / 常规单路净室 `medium` 审 / 高危切跨厂商异构审），审查窗严格一次性只读、禁开 `xhigh`、只报有实证的 `P0/P1`。
4. **防“文档滞后于代码”**：API 以代码头文件/注释为唯一真相；项目 `AGENTS.md` 配 3~5 行“代码路径 → 必更活文档”映射，交付前由主控窗同轮增量同步。
5. **防“规则越攒越臃肿/跨项目串味”**：内置**有界自纠正**（全局 `SKILL.md ≤ 120` 行、项目红线 `≤ 15` 条，优先升维进测试/脚本并删旧合新）与**跨项目分流阀**（项目坑永不污染全局）。

---

## 快速安装（一行命令，免 `git clone`）

安装向导会自动检测你本机已安装的 CLI（`hc` / `codex` / `antigravity` / `grok` / `claude`），推荐最匹配的组合档位并完成全部配置：

### Windows（PowerShell）

```powershell
irm https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.ps1 | iex
```

### macOS / Linux

```bash
curl -fsSL https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.sh | bash
```

> **后续升级**：直接重跑上面同一行命令即可原地覆盖更新到最新版本（不会修改你的 `~/.codex/config.toml` 或自定义模板）。

<details>
<summary>高级选项：一行切全 GPT / 关闭 Fast 省额 / 本地克隆 / 一键卸载</summary>

```powershell
# Windows 一行锁定指定 Release 版本安装（支持分支、vX.Y.Z 标签或 Commit SHA）
$env:HERDR_KIT_REF='v1.0.1'; irm https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/v1.0.1/install.ps1 | iex

# Windows 一行免克隆直接切到全 GPT（gpt-only，自动清理旧档位互斥模板）
$env:HERDR_KIT_PROFILE='gpt-only'; irm https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.ps1 | iex

# Windows 本地克隆 + 指定档位非交互安装（加 -DisableFast 可切回 Standard 省额；加 -SetupAgyTitle -SetupAgyAllowHc 可一并配好 Antigravity 标题同步与 hc 最小白名单）
git clone https://github.com/THonour99/herdr-multi-model-kit.git
cd herdr-multi-model-kit
.\install.ps1 -Profile gemini-gpt -NonInteractive -FixPath -SetupAgyTitle -SetupAgyAllowHc

# 一键干净卸载（不碰你的 config.toml、PATH 与自定义模板）
.\install.ps1 -Uninstall
```

```bash
# macOS / Linux 一行锁定指定 Release 版本安装（支持分支、vX.Y.Z 标签或 Commit SHA）
curl -fsSL https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/v1.0.1/install.sh \
  | HERDR_KIT_REF=v1.0.1 bash

# macOS / Linux 一行切到全 GPT（加 HERDR_KIT_FAST=0 可切回 Standard 省额）
curl -fsSL https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.sh \
  | HERDR_KIT_PROFILE=gpt-only bash -s -- --yes

# 一键干净卸载
./install.sh --uninstall
```

</details>

---

## 支持的 4 种设备组合（自动检测推荐）

无论你手头只有 GPT，还是 Gemini + GPT，或是三厂全齐，向导都会只安装匹配你设备的有效模板，并把本机档位写入全局 `SKILL.md`：

| 档位 ID | 设备已有工具 | 常规审查 | 高危审查（自动适配） |
|---|---|---|---|
| **`gemini-gpt`** | Antigravity (Gemini) + Codex (GPT) | `codex-review`（`gpt-6.3-astra`） | 全新只读 `codex-review-high`（GPT `high`，禁 `xhigh`）+ 按需主控 Gemini 复核 |
| **`claude`** | Antigravity + Codex + Claude Code | `codex-review`（`gpt-6.3-astra`） | 跨厂商 `claude-review`（`plan` 模式） |
| **`gpt-only`** | 仅 Codex (GPT) | `codex-review`（`gpt-6.3-astra`） | 全新只读 `codex-review-high`（`high` 档，禁 `xhigh`） |
| **`grok`** *(可选兼容)* | Antigravity + Codex + Grok | `codex-review`（`gpt-6.3-astra`） | 跨厂商 `grok-review`（仅限 `low` 档无记忆 `plan`；实测偏慢 ~2~3min，不作为默认自动推荐） |

> **关于 Codex Fast 模式**：全部 `codex-*` 模板默认显式启用 Fast 模式（`-c service_tier=priority`），不改动你的 `~/.codex/config.toml`；安装向导支持交互选择关闭（或非交互传 `-DisableFast` / `--no-fast` 切回 Standard 档）。所有模板均已显式锁定思考档位与沙箱模式，绝不隐式继承本机默认 `xhigh`。仓库另保留可选模板 `herdr-templates/agy-hydrogen-review.md`，有 Gemini 4 Hydrogen 权限的用户可按需手动复制启用（已调优至 `gemini-4-hydrogen-high` 甜点档）。

---

## 核心架构

### 1. 双层解耦（全局骨架 + 项目薄配置）

```text
【全局层 · 由本 Kit 安装 · 跨项目共享零污染】
├─ ~/.agents/skills/hc-multi-model-dev/
│   ├─ SKILL.md                           # 协作骨架、档位、净室审查、文档闭环与有界自纠正
│   └─ references/                        # 施工/审查/挑刺简报 + 通用/嵌入式 AGENTS.md 模板
└─ Herdr 模板（Windows: %APPDATA%\herdr-core\templates ｜ Unix: ~/.config/herdr-core/templates）
    └─ codex-impl / codex-impl-high / codex-review / codex-arch / codex-search + 高危审查模板

        ▲ 组合生效（冲突时：项目规则 > 全局默认，项目坑永不反写全局）

【项目层 · 每个仓库根目录 1 份 AGENTS.md（~25~40 行）】
└─ 只写本项目 4 样专属信息：① 硬红线（≤15 条） ② 客观构建/测试门禁 ③ 高危路径 ④ 活文档同步映射
```

### 2. Herdr 窗口生命周期与思考档位

| 窗口角色 | 生命周期 | 模板 | 默认模型与档位 | 核心职责 |
|---|---|---|---|---|
| **主控与门禁** | 常驻（1 个） | Antigravity 主会话 | 调度/门禁优先 `low`<br>常规 `medium` · 架构/契约 `high`（禁 `xhigh`） | 亲读核心契约/规范，聚焦架构讨论、定契约、拆白名单派单、高危终审、终验门禁与签核提交（重读库/试错/大文档改写外包 GPT 省额） |
| **并行只读调研** | 一次性（用完即关） | `codex-search` / 原生 `research flash` | `gpt-6.3-astra` (`low`) / 轻量只读探索 | 多方向低档并行扫代码/调用/新库体检，仅回传精炼摘要，避免撑爆主控上下文（`Carbon` 仅留作低频深挖） |
| **关键架构挑刺** | 一次性（用完即关） | `codex-arch` | `gpt-6.3-astra` (`high` · 只读) | 仅 **0→1 架构/不可逆接口冻结前** 启用，只问 3 点（硬伤 / 可砍过度设计 / 扩展锁死） |
| **主力施工** | 按任务开（可并行 2~3 窗） | `codex-impl` / `codex-impl-high` | `gpt-6.3-astra`<br>80% 日常 `medium` · 20% 硬坑 `high` | 白名单内写代码、补测试、改活文档并自闭环编译/单测试错；遇阻即停不绕路；并行窗禁碰共享配置与构建目录 |
| **净室只读审查** | 一次性（用完即关） | `codex-review` / 高危模板 | 常规 `medium` · 高危 `medium~high`<br>**审查禁开 `xhigh`** | 干净只读上下文扫 `git diff`，仅报有实证的 `P0/P1`，收完即 `hc kill && hc rm` |

---

## 新项目 60 秒上手

1. **生成项目 `AGENTS.md`**：在 Herdr 中打开目标仓库启动主控窗，直接发送：
   - **嵌入式项目（MCU / RTOS / BSP / 固件）**：
     > 按 `hc-multi-model-dev` 的嵌入式模板，结合当前仓库生成一份 `AGENTS.md`（先出草案给我过目）。
   - **通用项目（后端 / 前端 / 工具脚本）**：
     > 按 `hc-multi-model-dev` 的通用模板，结合当前仓库生成一份 `AGENTS.md`（先出草案给我过目）。
   - 也可直接参考填好的实战示例：[嵌入式示例](examples/AGENTS.embedded.example.md) · [Web/后端示例](examples/AGENTS.webapp.example.md)。
2. **30 秒首测开窗 & 按需触发多模型协作**：
   - 首次安装验通 `hc` 真开子窗：直接发送 `用 codex-search 扫一下本仓库的构建与测试命令并回报`（侧栏主对话下会出现子会话并回传结果，需要分屏盯屏时可让主控执行 `herdr-app do terminal.keep --terminal <id> --place right`）；
   - 极小 1~2 行必过修改/纯问答：主控窗直接完成，零多余开窗；凡涉及多轮编译/单测试错或改多文件，统一派 `codex-impl`；
   - 正式功能/重构：说“按 `hc-multi-model-dev` 多模型流程推进”（0→1 重大设计加一句“先用 `codex-arch` 挑刺再施工”）；
   - 并行提速：互不重叠的独立模块可要求并行开 2~3 个 `codex-impl` 窗，共享工程文件统一交主控窗收口构建。
   - 更多场景（0→1 挑刺、分屏盯屏、档位省额口诀、10 条常用口令）见 **[完整使用教程 docs/USAGE.md](docs/USAGE.md)**。

---

## 仓库结构

```text
herdr-multi-model-kit/
├── VERSION                            # 单一真相 SemVer 版本号（与 CHANGELOG / Git Tag 对齐）
├── CHANGELOG.md                       # Keep a Changelog 中英双语变更记录
├── CONTRIBUTING.md                    # 贡献规范与提交门禁指引
├── AGENTS.md                          # 本仓库自举协作与发版规范
├── README.md / README.en.md           # 中英双语项目说明
├── install.ps1                        # Windows 远程/本地双模引导安装向导（纯 ASCII，兼容 PS 5.1/7）
├── install.sh                         # macOS/Linux 远程/本地双模引导安装向导
├── docs/
│   └── USAGE.md                       # 完整实战使用教程、分屏技巧、档位选型与高频口令速查
├── skills/hc-multi-model-dev/
│   ├── SKILL.md                       # 全局多模型协作骨架（严格 ≤ 120 行）
│   └── references/
│       ├── brief-implementer.md       # 通用施工任务简报（含 Bug 复现与性能优化基线要求）
│       ├── brief-reviewer.md          # 净室 P0/P1 审查 + 0→1 架构 3 问挑刺简报
│       ├── brief-diagnostics-and-handoff.md # 只读根因诊断、爆炸半径预查与 15 行换窗交接快照
│       ├── embedded-agents-template.md# 嵌入式项目 AGENTS.md 起步模板
│       └── ledger-and-agents-template.md # 通用项目 AGENTS.md 与台账模板
├── herdr-templates/                   # 9 个标准 Herdr 模板（向导按设备自动选装）
├── examples/                          # 填好的脱敏 AGENTS.md 示例（嵌入式 / Web 后端）
├── scripts/
│   ├── hc-spawn.ps1 / hc-spawn.sh     # 首次拉起 Herdr 模板：超长/多行自动落盘 + 3 次梯度补发 Enter 防吞回车
│   ├── hc-send.ps1 / hc-send.sh       # 向已有子窗续发长指令：自动落盘 + turn 感知补发 Enter
│   ├── hc-handoff.ps1 / hc-handoff.sh # 自动采集 git / hc 现场生成 15 行交接快照（可选一键开新主控窗）
│   ├── check_sanitize.py              # 脱敏与防泄密门禁脚本
│   ├── check_kit_integrity.py         # 无 BOM / 纯 ASCII / +x 权限位 / 版本与模板防回归校验
│   └── check_release_version.py       # 按 Conventional Commits 自动判别 MAJOR/MINOR/PATCH/NONE 与 CHANGELOG 同步
├── .githooks/                         # pre-commit / pre-push 自动脱敏与防回归钩子
└── .github/
    ├── ISSUE_TEMPLATE/                # Bug 反馈与功能建议模板
    ├── PULL_REQUEST_TEMPLATE.md       # PR 自查清单
    └── workflows/
        ├── sanitize-gate.yml          # GitHub Actions 脱敏 + 三平台防回归 CI 门禁
        └── release.yml                # 推送 vX.Y.Z 标签自动提取 CHANGELOG 发布 GitHub Release
```

---

## 二次维护与内置脱敏门禁

如果你 Fork 本仓库并打算持续同步团队规范，内置的 [scripts/check_sanitize.py](scripts/check_sanitize.py) 会在每次提交与推送前自动拦截个人路径、非系统盘路径、Token/私钥、私网地址、禁入库配置文件以及本机自定义敏感词：

```bash
# 启用 pre-commit 与 pre-push 双钩子
git config core.hooksPath .githooks

# 可选：在本机创建被 .gitignore 忽略的个人/公司敏感词表（每行 1 词或 re:<正则>，永不入库）
# .sanitize-blocklist.local

# 手动全量扫描
python scripts/check_sanitize.py --all --check-git-author
```

---

## 常见问题（Troubleshooting）

- **Windows 下 `hc run <template>` 报 `cannot start "sh": sh: not found on PATH`**：  
  安装向导第 4 步会自动从 `git` 位置探测 `Git\usr\bin\sh.exe` 并提示加入用户 `PATH`（或运行 `.\install.ps1 -FixPath`），更新后重启 Herdr / 终端即可生效。无 `sh` 环境下也可降级使用 `hc run --bg --name <pane> --cwd <repo> -- codex ...` 直启。
- **Windows 下 Codex 模板启动或二次续发停在 `idle`（消息卡在输入框没提交）**：  
  Windows ConPTY + Codex TUI 在接收超长/多行 Bracketed Paste（`[Pasted Content]`）时容易吞掉末尾回车；首次开窗用 `scripts/hc-spawn.ps1` / `hc-spawn.sh`，二次续发用 `scripts/hc-send.ps1` / `hc-send.sh`（均自动把超过 300 字或含换行的消息落盘成临时简报文件，并带 3 次梯度 `hc keys <pane> enter` 兜底与 `[STUCK]` 显式报错）。
- **Antigravity 或 `gpt-only` 主控调 `hc` 反复弹审批 / Antigravity 侧栏只显示 `1 / 2 / 3`**：  
  安装向导第 4 步已按设备自动适配：Antigravity 用户可一键配 `agy-title.js`（同步 AI 摘要到 Herdr 侧栏）与 `hc` + 只读 `git` 最小白名单（自动备份 `settings.json.bak`，重启旧 `agy` 生效）；`gpt-only` 用户可一键写入 `~/.codex/rules/herdr-multi-model-kit.rules`（仅放行 `hc` 协作子命令，排除 `server/exec/file`，且不创建任何 `.gemini` 文件）。
- **`gpt-only` 用户手动启动 Codex 主控窗时找不到 `$HC_TERMINAL_ID`**：  
  在 Herdr 内启动 Codex 当主控时请务必带上 `--no-daemon`（如 `codex --no-daemon`），否则其子命令可能脱离 `hc` 上下文执行。

---

## License

[MIT](LICENSE)
