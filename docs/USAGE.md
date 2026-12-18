# Caliper 使用手册

在 Herdr 里把目标、不能改变的行为和验收条件告诉主控。清楚的修改可以由主控直接完成。需要独立证据、另一种专业能力或能并行推进时，再引入协作者。

## 1. 环境准备

| 工具 | 用途 |
|---|---|
| Herdr Core 和 `hc` | 用 `hc ls`、`hc --skill` 核对当前核心与原生用法。 |
| Codex CLI | 运行 `codex-*` 模板。Windows 需要能找到 `sh.exe`，例如 Git for Windows 的 `Git\usr\bin`。 |
| Antigravity、Claude Code、Grok | 按本机订阅、可用工具和项目复核要求选择。只用 Codex 可以选 `gpt-only`。 |
| Git | 可选。并发写隔离（`git worktree`）和差异审查需要 Git；普通原地施工不要求 Git。 |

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

远程安装见[快速开始](../README.md#快速开始)，各档位需要的 CLI 见下方的[选择能力](#22-选择能力)。向导检测 CLI、选择模型与 Fast 模式，将主 Skill 与项目初始化 Skill 安装到 `~/.agents/skills/caliper/` 和 `~/.agents/skills/caliper-init/`。`roles/` 保存通用职责，`herdr-templates/` 保存启动命令和角色标记。安装器合成独立的 Herdr 模板。不要把源模板直接复制到模板目录。运行时无需 Alma 或 pstack。

Windows 找不到 `sh.exe` 时，先确认已安装 Git for Windows，再在仓库根目录运行 `.\install.ps1 -FixPath`，重启 Herdr 以刷新 PATH。

**固定版本安装**时，安装脚本与下载包使用同一引用（以 `v2.1.0` 为例）：

```powershell
$installer = Invoke-RestMethod https://raw.githubusercontent.com/kovarit/caliper/v2.1.0/install.ps1
& ([scriptblock]::Create($installer)) -Ref v2.1.0
```

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/v2.1.0/install.sh | CALIPER_REF=v2.1.0 bash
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

**关闭模板的 Fast 参数或继承本机默认模型**。`-DisableFast`、`--no-fast` 或环境变量 `CALIPER_FAST=0` 会移除受管 Codex 模板中的 `-c service_tier=priority`（不会改动 `~/.codex/config.toml`）。可用 `-CodexMainModel` / `--codex-main-model` 和 `-CodexSearchModel` / `--codex-search-model` 分别指定主模型与调研模型；传入 `default` 时会省略 `-m`，直接继承本机 `~/.codex/config.toml` 的默认模型。

### 2.3 原地升级与卸载

重跑同一安装器会读取 `.kit-config`。需要重新选择时使用 `-Reconfigure` / `--reconfigure`。首次升级先核对模板目录和安装器提示。`.caliper-templates.sha256` 用于识别受管模板。对保留下来的自定义文件，先比较角色正文、模型和启动权限，再决定是否自行迁移。同名旧文件仍可能被 Herdr 调用。

启用 Antigravity 白名单时会迁移旧版 Git 宽泛规则及已退役的包装脚本放行规则，保留用户自定义规则，并为受管 `hc` 规则补齐 `put` 与 `keep`。升级同时会精准移除 `~/.agents/skills/caliper/scripts/` 中已知的旧版受管脚本，保留用户自行放入的自定义文件（目录清空后自动删除空目录）。Git 仅对固定查询添加普通 `command` 权限，例如 `git status --short` 和 `git diff --stat`。切换到 `gpt-only` 后不会主动修改 `.gemini`，原先的设置可能继续有效。旧版丢失授权偏好时，可明确选择 `-SetupAgyAllowHc` 或 `--setup-agy-allow-hc`。安装器会尝试回滚可捕获的失败，恢复失败时保留提示中的备份。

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

4. **新项目一键生成或体检 `AGENTS.md`**：进入任意新仓库后，直接给主控发送 `/caliper-init`（Codex 也可用 `$caliper-init`）。该 Skill 会只读识别项目类型（通用 / 嵌入式）、真实构建与测试命令、高风险路径及现有 Skill，按 `AGENTS.md` 规范起草精简草案（目标 40–100 行、硬上限 ≤ 150 行、硬红线 ≤ 15 条），**先展示确认再写入**；若项目已有 `AGENTS.md` 则自动转为最小增量体检模式。

也可手动参考[通用与嵌入式起步模板](../skills/caliper/references/agents-templates.md)、[嵌入式示例](../examples/AGENTS.embedded.example.md)和 [Web 项目示例](../examples/AGENTS.webapp.example.md)。写入前用当前工程的硬件、工具链、约束和测试入口替换示例。

## 4. 选择协作方式

| 当前问题 | 主控可以怎样处理 |
|---|---|
| 调用方已知的多文件修复 | 直接修改并验证原缺陷和相邻成功路径。 |
| 不确定某个配置是否生效 | 让 `codex-search` 查真实构建选择，主控同时核对消费端。 |
| 需要冻结公共接口 | 让 `codex-arch` 比较候选接口，先确定可验证的输入输出示例。 |
| 两项实现相互独立 | 按职责派给 `codex-impl` 或 `codex-impl-high`，共享配置和构建目录由一个人负责。 |
| 有实质风险或项目要求独立审查 | 在带只读工具限制的新上下文检查候选版本、未跟踪文件和调用路径。 |
| 需要独立复现实验 | 给 `codex-verify` 明确的目标、命令、输入、预期和可写产物范围。该模板有工作区写权限，不能用于仅允许只读的审查。 |

按需查看[工程方法](../skills/caliper/references/methods.md)、[分工与跨机](../skills/caliper/references/delegation.md)和[任务简报](../skills/caliper/references/briefs.md)。对照实验见[同一基线的三组样本](../benchmarks/README.md)。

### 原生派工、回执与文件传递

Caliper 直接使用 Herdr 原生 `hc` 原语，不再额外包装 `hc-spawn` / `hc-send` / `hc-handoff` / `hc-scope`：

```bash
# 1. 启动后台子窗并传入角色标签（hc 自动包裹 <hc from="..." reach="hc send ...">）
hc run --bg --json --name fix --cwd "$PWD" --label caliper.role=impl --label caliper.tier=medium codex-impl "修复交接计数并跑对应回归"

# 2. 传递长简报或跨机简报（落盘在目标终端专属目录，只读沙箱也可读取）
hc put --json fix /path/to/brief.md
hc send --json fix "Read <returned-path> and execute the brief."

# 3. 进行中纠偏 / 上一轮结束后续发 / 等待全部子窗
hc send --json --if working fix "同时覆盖空列表"
hc send --json --wait fix "复查并列出验证结果"
hc wait --children all

# 4. 慢构建或长测试放进后台终端，不阻塞主控收消息
# 需要读日志/告警数/测试细节时不加 --rm，确认证据后再 hc rm：
hc run --bg --no-notify --name tests -- pytest
hc wait tests && hc read tests --lines 100 && hc rm tests
# 仅需退出码（或构建工具已自留日志）时可用 --rm：
hc run --bg --rm --no-notify --name check -- <command>
hc wait check
```

- **检查 `first_message` 回执与回报兜底**：若返回 `sent: false` 或 `status: blocked`（例如权限/信任弹窗），先 `hc read <t>` 查看现场，切勿盲目补回车或用 `--force`。在 Windows ConPTY + Codex TUI 下，若 `sent: true` 但 `started: false` 且未阻塞，先 `hc read <t>` 确认停在 `›` 输入框的正是本次派发的文本（非用户草稿或未确认弹窗），再补发**至多一次** `hc keys <t> enter` 并用 `hc get`/`hc wait` 核实已进入 `working`，不要重发全文。若本机配置了 `notes = false`，需在简报中显式写明回报对象或通过 `hc wait` + `hc read` 收集结果。
- **跨机协作**：通过 `hc machine ls` 查看远端主机，直接用 `hc run --bg --on <box>`、`hc exec --on <box>`、`hc file read|edit --on <box>` 和 `hc put <box/t> <file>` 在远端执行。
- **并发写隔离与交接**：默认在原目录工作；确实存在并发写冲突时，先确认依赖的未提交修改（`git worktree add --detach ../wt-fix HEAD` 不会自动带入主目录未提交改动），用 `git -C ../wt-fix status --short` 和 `git -C ../wt-fix diff --binary HEAD` 导出到临时补丁文件并兼顾未跟踪文件，主目录集成验证且获准丢弃副本后再 `git worktree remove --force`。换主控时用 `git status --short` + `hc ls --json` 按 `parent`/`cwd` 核实子窗归属，注意旧主控退出会结束未带 `--outlive-parent` 的子窗；新主控对未确认状态标 `UNVERIFIED` 不重复派工，可选用 `herdr-app do tab.new --name resume --folder "$PWD" --argv '["agy"]' --task "..."`（Codex 主控改用 `--argv '["codex","--no-daemon"]'`）开启新标签。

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

也可以直接点名让另一个模型参与：

- “这个需求让 Gemini 独立出一份方案，先不要看我的方案。”对应架构角色。主控只传原始需求、必要背景、约束和判断标准，各方交回方案后再对照。随档位安装的架构模板只有 `codex-arch`，其他厂商的受管模板都是审查模板。
- “这个方案让 Claude 挑挑问题。”对应架构角色，这次是检查已有方案，可以把方案一起交给对方。
- “让 GPT 审一下刚才的改动。”对应审查角色，使用 `codex-review`，高风险改动可用 `codex-review-high`。
- “让 Claude 或 Grok 从另一家的角度审一下。”对应审查角色，使用当前档位安装的 `claude-review` 或 `grok-review`；有 Hydrogen 权限时也可用 `agy-hydrogen-review`。

审查默认最多两轮：第一轮找问题，第二轮检查这些问题是否修好、修复是否引入新问题。第二轮后仍未解决的问题由主控核实并在交付时列出；只有你明确要求时才继续增加轮数。

## 8. 可选审查模板与项目维护

有 Hydrogen 访问权限且使用 Antigravity 档位时，在本地仓库运行 `./install.sh --install-hydrogen-review` 或 `.\install.ps1 -InstallHydrogenReview`。核对 `hc templates`。该模板以 `plan` 模式启动，限制 Shell，主控传入可访问的差异和必要上下文，再用 `hc read` 读取结论。

仓库维护者可启用 `.githooks` 并运行以下检查。请使用可用的 Python 3 解释器。

```bash
git config core.hooksPath .githooks
python3 scripts/check_kit_integrity.py
python3 scripts/check_sanitize.py --all --check-git-author
python3 scripts/check_release_version.py
```
