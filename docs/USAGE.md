# Caliper 使用手册

在 Herdr 里把目标、不能改变的行为和验收条件告诉主控。清楚的修改可以由主控直接完成。需要独立证据、另一种专业能力或能并行推进时，再引入协作者。

## 1. 环境准备

| 工具 | 用途 |
|---|---|
| Herdr Core 和 `hc` | 用 `hc ls`、`hc --skill` 核对当前核心与原生用法。桌面布局和摘要可选。 |
| Codex CLI | 运行 `codex-*` 模板。Windows 需要能找到 `sh.exe`，例如 Git for Windows 的 `Git\usr\bin`。 |
| Antigravity、Claude Code、Grok | 按本机订阅、可用工具和项目复核要求选择。只用 Codex 可以选 `gpt-only`。 |
| Git 和 Python | Bash 派工辅助脚本用 Python 3 解析回执。隔离副本和摘要上报需 Git 与 Python 3.8+。直接在原目录施工不要求 Git。 |

现有仓库可以直接开始，无需生成 `.caliper/` 或 `AGENTS.md`。主控优先读取项目现有指引，核对当前构建目标、源码和配置。工程有专用 Skill 时先确认工作窗口能访问它。没有共享路径时，传递必要的操作说明和输入即可。

## 2. 安装、切换与升级

### 2.1 安装当前版本

验证本地修改时，在完整仓库的根目录运行安装器。网上的安装命令读取所选远端版本，未合入的变更只在本地可用。

```powershell
.\install.ps1
```

```bash
./install.sh
```

远程安装见[快速开始](../README.md#快速开始)，各档位需要的 CLI 见下方的[选择能力](#22-选择能力)。向导检测 CLI、选择模型与 Fast 模式，安装到 `~/.agents/skills/caliper/`。`roles/` 保存通用职责，`herdr-templates/` 保存启动命令和角色标记。安装器合成独立的 Herdr 模板。不要把源模板直接复制到模板目录。运行时无需 Alma 或 pstack。

Windows 找不到 `sh.exe` 时，先确认已安装 Git for Windows，再在仓库根目录运行 `.\install.ps1 -FixPath`，重启 Herdr 以刷新 PATH。

**固定版本安装**时，安装脚本与下载包使用同一引用（以 `v1.4.0` 为例）：

```powershell
$installer = Invoke-RestMethod https://raw.githubusercontent.com/kovarit/caliper/v1.4.0/install.ps1
& ([scriptblock]::Create($installer)) -Ref v1.4.0
```

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/v1.4.0/install.sh | CALIPER_REF=v1.4.0 bash
```

以下集成均可选，启用后重新打开对应会话。

| 用途 | PowerShell | Bash |
|---|---|---|
| Antigravity 侧栏动态标题 | `-SetupAgyTitle` | `--setup-agy-title` |
| Antigravity 放行部分 `hc` 命令和只读 Git 查询 | `-SetupAgyAllowHc` | `--setup-agy-allow-hc` |
| 为 Codex 写入 `hc` 协作规则 | `-SetupCodexAllowHc` | `--setup-codex-allow-hc` |
| 在 `~/.codex/AGENTS.md` 添加 Caliper 触发说明 | `-SetupCodexAgents` | `--setup-codex-agents` |

例如，在本地仓库非交互安装 `gemini-gpt` 并启用动态标题和 Antigravity 放行规则，可按系统选择一条命令。

```powershell
.\install.ps1 -Profile gemini-gpt -NonInteractive -SetupAgyTitle -SetupAgyAllowHc
```

```bash
./install.sh --profile gemini-gpt --yes --setup-agy-title --setup-agy-allow-hc
```

### 2.2 选择能力

| 档位 | 准备的 CLI | 常用主控 | 可选的高风险复核路径 |
|---|---|---|---|
| `gpt-only` | Codex | Codex | `codex-review-high`，同源新上下文 |
| `gemini-gpt` | Antigravity（Gemini）、Codex | Antigravity | `codex-review-high`，需要时由另一厂商独立核对 |
| `claude` | Antigravity、Codex、Claude Code | Antigravity | `claude-review` |
| `grok` | Antigravity、Codex、Grok | Antigravity | `grok-review` |

项目规定跨厂商复核时，核实实际作者与审查者。模型档位、模板名称和新窗口都不能单独证明满足要求。缺少指定能力时继续完成其他工作，明确缺口。

```powershell
.\install.ps1 -Reconfigure -Profile gpt-only -DisableFast
```

```bash
./install.sh --reconfigure --profile gpt-only --no-fast
```

**关闭模板的 Fast 参数**。`-DisableFast`、`--no-fast` 或环境变量 `CALIPER_FAST=0` 会移除受管 Codex 模板中的 `-c service_tier=priority`。安装器不会写入 Standard 覆盖值，也不会改动 `~/.codex/config.toml`。如果个人配置仍指定 `service_tier = "priority"`，会话仍可能使用 Fast。可用 `-CodexMainModel` / `--codex-main-model` 和 `-CodexSearchModel` / `--codex-search-model` 分别指定主模型与调研模型。

### 2.3 原地升级与卸载

重跑同一安装器会读取 `.kit-config`。需要重新选择时使用 `-Reconfigure` / `--reconfigure`。首次升级先核对模板目录和安装器提示。`.caliper-templates.sha256` 用于识别受管模板。对保留下来的自定义文件，先比较角色正文、模型和启动权限，再决定是否自行迁移。同名旧文件仍可能被 Herdr 调用。

启用 Antigravity 白名单时会迁移已知的旧版 Git 宽泛规则并保留自定义规则。Git 仅对固定查询添加普通 `command` 权限，例如 `git status --short` 和 `git diff --stat`。切换到 `gpt-only` 后不会主动修改 `.gemini`，原先的设置可能继续有效。旧版丢失授权偏好时，可明确选择 `-SetupAgyAllowHc` 或 `--setup-agy-allow-hc`。安装器会尝试回滚可捕获的失败，恢复失败时保留提示中的备份。

```powershell
.\install.ps1 -Uninstall
```

```bash
./install.sh --uninstall
```

## 3. 验证安装与首次协作

1. 新终端中运行 `hc templates`。确认有 `codex-search`、`codex-impl`、`codex-review` 和 `codex-verify`。检查安装后的模板包含完整职责，没有未展开的 `caliper-role` 标记。
2. 在项目目录的 Herdr 会话启动主控。Codex 使用 `codex --no-daemon` 保留 `HC_TERMINAL_ID`。使用 Antigravity 时可启动 `agy`。
3. 让主控执行“用 codex-search 只读核实本仓库的构建与测试入口，给出源码位置”。确认出现子窗并检查实际返回的命令和依据。模板列表只能证明发现模板，该测试也只覆盖调研链路。

可按需参考[通用起步模板](../skills/caliper/references/ledger-and-agents-template.md)、[嵌入式](../examples/AGENTS.embedded.example.md)和 [Web 项目](../examples/AGENTS.webapp.example.md)的规则示例。写入前用当前工程的硬件、工具链、约束和测试入口替换示例。

## 4. 选择协作方式

| 当前问题 | 主控可以怎样处理 |
|---|---|
| 调用方已知的多文件修复 | 直接修改并验证原缺陷和相邻成功路径。 |
| 不确定某个配置是否生效 | 让 `codex-search` 查真实构建选择，主控同时核对消费端。 |
| 需要冻结公共接口 | 让 `codex-arch` 比较候选接口，先确定可验证的输入输出示例。 |
| 两项实现相互独立 | 按职责派给 `codex-impl` 或 `codex-impl-high`，共享配置和构建目录由一个人负责。 |
| 有实质风险或项目要求独立审查 | 在带只读工具限制的新上下文检查候选版本、未跟踪文件和调用路径。 |
| 需要独立复现实验 | 给 `codex-verify` 明确的目标、命令、输入、预期和可写产物范围。该模板有工作区写权限，不能用于仅允许只读的审查。 |

按需查看[九项工程方法](../skills/caliper/references/playbooks.md)、[分工依据](../skills/caliper/references/delegation.md)和[交接简报](../skills/caliper/references/context.md)。对照实验见[同一基线的三组样本](../benchmarks/README.md)。

### 派工和续发回执

从 Caliper 仓库运行以下示例。三条命令分别适用于启动、尚在执行和上一轮结束后的时刻。先查看上一条回执再决定下一步。

```powershell
.\scripts\hc-spawn.ps1 -Name fix -Cwd $PWD.Path -Template codex-impl -Prompt '修复交接摘要计数并验证'
.\scripts\hc-send.ps1 -Guide -Target fix -Message '同时覆盖空列表'
.\scripts\hc-send.ps1 -Wait -Target fix -Message '复查并列出验证结果'
```

```bash
./scripts/hc-spawn.sh fix "$PWD" codex-impl '修复交接摘要计数并验证'
./scripts/hc-send.sh --guide fix '同时覆盖空列表'
./scripts/hc-send.sh --wait fix '复查并列出验证结果'
```

- `hc-spawn` 用 `hc run --bg` 发送首条任务，通过多个 `--label` 同时传入 `caliper.role` 和 `caliper.tier`。有文件清单时增加 `caliper.whitelist`，写出简报文件时增加 `caliper.brief`。用 `hc get fix --json` 可以查看实际标签。
- 超过 300 字符或含换行的消息默认写入简报。只读任务或远端无法访问本地简报时，用 `--no-spill` / `-NoSpill` 内联。Windows 输入停留在提示框时先用 `hc read fix` 检查现场，脚本不会轮询或补按回车。
- 同窗由一个主控派新任务。`hc-send` 预检发现 `working` 就拒发，`idle` 用 `--if idle` 原子检查。`hc 0.1.23` 不支持 `--if done`，已完成窗口预检后直接发送，多人同时派工仍可能串入另一轮。
- `--guide` 用 `hc send --if working`，可收到 `started:false`。检查最终成果是否落实补充要求。引导与 `--wait` 互斥。用户改变需求时更新受影响的分工和验收依据，保留无关进度。
- `--wait` 使用 `hc send --wait` 并输出原生等待对象。多个子窗用 `hc wait --children all`。一次调用只等待一次。`message` 时先接收消息，`timeout` 时重新评估，`not_started` 时先查看窗口。窗口 `blocked` 时处理具体阻碍。
- 脚本判定阻塞或未送达返回 9，条件不符、未确认或等待提前结束返回 10，窗口退出返回 11。原生命令的非零返回码直接透传。

### 工作目录与交接

默认在原目录工作。`--whitelist` / `-Whitelist` 是逗号分隔的相对路径，传入提示和标签，不强制限制写入。显式 `--isolate --whitelist` / `-Isolate -Whitelist` 才准备独立副本。副本不含 Git 历史和忽略的依赖。保留标准错误里的 `CALIPER_SCOPE`，子窗退出后按[检查与回写步骤](../skills/caliper/references/playbooks.md#4-scoped-writes)操作。准备失败不会转到原目录施工。

换主控时可用 `hc-handoff` 补充 Git 和子窗信息。有主控 ID 时按直属子窗筛选。没有 ID 时仅纳入工作目录与当前目录或本库隔离副本匹配的子窗，跳过目录未知的窗口。最多列出 15 条 Git 状态记录，`(+N more)` 表示仍有省略。交接时写明当前任务、决策、改动归属和未验证项，新主控先核实现场再继续。只读任务直接在对话中交接。

## 5. Herdr 子会话与分屏

`hc run --bg` 创建后台子窗。需要观察当前子窗时，可把下例中的 `t12` 换成实际地址。收回窗口不终止进程。

```bash
herdr-app do terminal.keep --terminal t12 --place right
herdr-app do terminal.park --terminal t12
```

## 6. 核对结果与成本

调研结果互补时合并并保留依据。出现冲突时，先对齐版本、配置和观察路径，再选能区分两种结论的最小检查。执行者可以回报 `completed`、`partial` 或 `blocked`。这些词描述负责范围。主控还需核对合并后的用户路径、测试证据和未验证事项。

需要比较协作成本时，对相同输入记录总耗时、人工干预、真实缺陷、误报和可得用量。模型档位由本机配置决定。一次成功无法证明另一档位更好。

## 7. 直接给主控的任务示例

- “保持现有公共接口，修复空列表导入失败。保留已有修改，跑对应回归。”
- “检查这个字段是否仍有旧版本读取。只读，给证据，不改文件。”
- “接口确定后并行做读取端和写入端，最后用相同样本跑一次互通测试。”
- “刚确认还要兼容旧字段，补充给正在工作的窗口。不要重复启动。”
- “在当前版本核实编译目标、链接结果和板上行为。没有授权操作设备，板上部分单列未验证。”

## 8. 可选审查模板与项目维护

有 Hydrogen 访问权限且使用 Antigravity 档位时，在本地仓库运行 `./install.sh --install-hydrogen-review` 或 `.\install.ps1 -InstallHydrogenReview`。核对 `hc templates`。该模板以 `plan` 模式启动，限制 Shell，主控传入可访问的差异和必要上下文，再用 `hc read` 读取结论。

仓库维护者可启用 `.githooks` 并运行以下检查。请使用可用的 Python 3 解释器。

```bash
git config core.hooksPath .githooks
python3 scripts/check_kit_integrity.py
python3 scripts/check_sanitize.py --all --check-git-author
python3 scripts/check_release_version.py
```

## 9. Herdr 只读协作摘要

首次安装默认关闭 UI，升级沿用已保存的选择。状态栏与侧栏按主控显示任务、协作窗口和最近报告。`done`、`idle` 和历史验收记录都不能证明当前代码通过。导航和预览不会替代执行验证。原有 `.caliper/pipeline.json` 和 `<git-dir>/caliper-run.json` 保留在原处，新面板不再读取。

### 安装与切换布局

```powershell
.\install.ps1 -InstallHerdrUI
herdr-app do layout.switch --name caliper
```

```bash
./install.sh --install-herdr-ui
herdr-app do layout.switch --name caliper
```

每个 `HERDR_APP_HOME` 单独保存 `.caliper-ui.sha256`。旧版无清单时在原安装目录明确启用，仅接管哈希匹配的原版文件。关闭前先切换回常用布局，再运行 `./install.sh --no-herdr-ui` 或 `.\install.ps1 -NoHerdrUI`。也可以通过 `CALIPER_HERDR_UI=1` 或 `0` 明确选择。

### 主控上报与清理

在目标工作树运行，要求主控的 `HC_TERMINAL_ID`、Git 和 Python 3.8+。Windows 使用 `python`，Unix 使用 `python3`。只读任务跳过上报。下面的数字和标识仅作示例，使用时替换为实际任务和结果。

```bash
report="$HOME/.agents/skills/caliper/scripts/hc-report.py"
python3 "$report" --run-id rx-42 --goal '修复接收溢出' --stage '开发'
python3 "$report" --run-id rx-42 --goal '修复接收溢出' --stage '交付' \
  --review APPROVE 0 0 --gate '主机测试' 0 'ctest 32/32' --gate '板上验证' '?' '未连接设备'
python3 "$report" --run-id rx-42 --clear
```

每次上报完整替换 `<git-dir>/caliper-runs/<编码后的主控地址>.json`，未传字段同时清空。每轮使用独立的 `run-id`，修改代码后移除过时结果。只上报简短摘要，避免敏感信息。侧栏和状态栏在可见时各自每 15 秒读取一次，超过 30 分钟的报告不再显示。只读预览按字符串路径过滤，不能识别全部符号链接目标，请仅预览可信工程。
