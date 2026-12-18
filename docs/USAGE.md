# Caliper 完整使用教程

这份教程面向首次上手的开发者，覆盖 **环境准备 → 安装/切档 → 30 秒验通 → 完整任务实战 → 分屏控制 → 思考档位与省额口诀 → 高频口令速查**。

---

## 1. 前置准备（1 分钟核对）

| 工具 | 必须？ | 作用与注意事项 |
|---|---|---|
| **Herdr APP (`hc`)** | **必装** | 多终端编排核心；确保 `hc ls` 在终端可用 |
| **Codex CLI (`codex`)** | **必装** | 驱动全部 `codex-*` 施工/审查/调研模板（`npm install -g @openai/codex`） |
| **Antigravity (`agy`)** | 推荐 | 常驻主控窗（Gemini）；**Windows 用户请放行 `hc` 命令或关闭终端沙箱**，否则会报命名管道 `拒绝访问` |
| **Git for Windows** | Windows 必装 | Herdr 执行模板依赖 `sh.exe`；安装向导会自动探测 `Git\usr\bin` 并提示加入用户 `PATH`（更新后需重启 Herdr/终端生效） |
| **Claude Code (`claude`)** | 可选 | `claude` 档位跨厂商高危审查 |

---

## 2. 安装、切档、省额与升级

### 2.1 首次交互安装（自动检测本机 CLI 并推荐档位）

- **Windows（PowerShell 5.1 / PowerShell 7 均可）**：
  ```powershell
  irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
  ```
- **macOS / Linux**：
  ```bash
  curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh | bash
  ```

向导会自动完成：
1. 检测本机已安装 CLI（缺失 `hc` / `codex` 时给安装提示）；
2. 引导选择协作档位、是否启用 Codex Fast 模式（默认开启）、自定义模型 ID（修改主模型后，搜索模型默认值自动跟随）；
3. 安装全局技能至 `~/.agents/skills/caliper/`，并按所选档位部署对应 Herdr 模板；
4. Windows 下自动检查 `sh.exe` 并在需要时提示加入用户 `PATH`；
5. 若检测到本机安装了 Antigravity 且未选择 `gpt-only`，可选一键配置 **Herdr 动态会话标题同步**（替代 `1/2/3` 数字标签）与 **`hc` + 只读 `git` 最小白名单**（自动备份 `settings.json.bak`）；若选择 `gpt-only`（或显式传 `-SetupCodexAllowHc` / `-SetupCodexAgents`），可选一键写入 `~/.codex/rules/caliper.rules` 放行 Codex 主控调用 `hc` 协作子命令（自动排除 `server/exec/file`，且不碰 `.gemini`）及 `~/.codex/AGENTS.md` 3 行受管自动触发块（适配 Codex `>= 0.176.0`）。

启用 Antigravity 白名单时，安装器移除已知的旧版 Git 宽泛规则，保留自定义规则。Git 仅为固定查询添加普通 `command` 权限，例如 `git status --short`、`git diff --stat`、`git branch --show-current` 和 `git tag --list`。其他参数和沙箱外执行仍由宿主审批。未启用该选项时不会主动清理既有设置。常规升级切换到 `gpt-only` 时保留原授权选择，暂不修改 `.gemini`，旧规则可能继续有效。切回 Antigravity 后会按保存的选择迁移。若旧版已丢失该偏好，需重跑安装器并指定 `-SetupAgyAllowHc` 或 `--setup-agy-allow-hc`。安装或升级失败时留意回滚输出，若恢复失败，保留提示中的备份以便手动恢复。

### 2.2 一键切换档位（如切到全 GPT `gpt-only`）

重跑安装命令并指定目标档位即可；脚本会**自动删除旧档位遗留的互斥模板**，不会留下垃圾文件：

```powershell
# Windows：一行切到全 GPT（gpt-only）
$env:CALIPER_PROFILE='gpt-only'; irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex

# Windows：切到全 GPT 且关闭 Fast 模式（省约一半 Codex 额度）
$env:CALIPER_PROFILE='gpt-only'; $env:CALIPER_FAST='0'; irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
```

```bash
# macOS / Linux：一行切到全 GPT（gpt-only）
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh \
  | CALIPER_PROFILE=gpt-only bash -s -- --yes

# macOS / Linux：关闭 Fast 模式并自定义模型
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh \
  | CALIPER_PROFILE=gpt-only CALIPER_FAST=0 CALIPER_MAIN_MODEL=gpt-6.3-astra bash -s -- --yes
```

> **提示**：如果你关闭了 Fast 模式，但个人 `~/.codex/config.toml` 里仍写着 `service_tier = "priority"`，安装向导会在第 4 步提醒你按需注释该行。

### 2.3 原地升级与干净卸载

- **升级到最新版（老用户零交互静默升级）**：首次安装后会把档位、模型与集成选项保存在 `~/.agents/skills/caliper/.kit-config`；日后重跑同一行 `irm ... | iex` 或 `curl ... | bash` 会**自动复用上次配置、跳过全部问答直接原地升级**，不碰 `~/.codex/config.toml` 与自定义模板。如需重新选择配置，追加 `-Reconfigure`（Windows）或 `--reconfigure`（macOS/Linux）。
- **关于各 Agent 自动触发差异**：Antigravity / Claude Code 通过 `SKILL.md` 的 `description` 自动触发；Codex CLI `>= 0.176.0` 默认在启动列表隐藏 `description`，选择 `gpt-only`（或传 `-SetupCodexAgents` / `--setup-codex-agents`）时安装器可一键向 `~/.codex/AGENTS.md` 写入 3 行受管触发块（卸载时自动无痕移除）。
- **干净卸载**：
  ```powershell
  # Windows（本地克隆目录）
  .\install.ps1 -Uninstall
  ```
  ```bash
  # macOS / Linux（本地克隆目录）
  ./install.sh --uninstall
  ```

---

## 3. 启动主控窗 & 30 秒首测验通

### Step 1：在 Herdr 中启动主控窗
- **`gemini-gpt` / `claude` 用户**：在 Herdr 中用目标仓库目录打开 Antigravity 会话作为常驻主控。
- **`gpt-only`（纯 GPT）用户**：在 Herdr 终端中**务必带 `--no-daemon`** 启动 Codex 当主控，否则子命令会脱离 `hc` 上下文丢失 `$HC_TERMINAL_ID`：
  ```bash
  codex --no-daemon -m gpt-6.3-astra -c model_reasoning_effort=medium
  ```
  > 注：Codex 原生已将对话摘要推送到 Herdr 侧边栏标题，无需额外标题钩子；安装向导在 `gpt-only` 下支持一键写入 `~/.codex/rules/caliper.rules` 放行 `hc` 协作子命令，并可选写入 `~/.codex/AGENTS.md` 3 行自动触发块（适配 Codex `>= 0.176.0` 隐藏 `description` 的特性）。派发与续发长任务时同样推荐走 `hc-spawn` / `hc-send`，简报优先落盘到 `<repo>/.git/caliper-briefs/`，自动规避 Windows ConPTY 粘贴吞回车与只读沙箱跨目录限制。

### Step 2：30 秒首测 `hc` 真开子窗
在主控窗中直接发送：
> 用 `codex-search` 扫一下本仓库的构建与测试命令并回报。

预期效果：
1. Herdr 侧栏会在当前主对话下方挂载一个只读子会话（`codex-search`）；
2. 子会话完成后自动回传带 `file:line` 的精炼摘要，并被主控 `hc kill && hc rm` 清理干净；
3. 如果这一步 30 秒内跑通，说明整套多模型编排链路已完全就绪。

### Step 3：60 秒给当前仓库生成 `AGENTS.md`
每个项目根目录只需一份 ~25~40 行的薄配置 `AGENTS.md`（与全局规则严格隔离）。在主控窗发送对应口令：
- **嵌入式项目（MCU / RTOS / BSP / 固件）**：
  > 按 `caliper` 的嵌入式模板，结合当前仓库生成一份 `AGENTS.md`（先出草案给我过目）。
- **通用项目（后端 / 前端 / 工具脚本）**：
  > 按 `caliper` 的通用模板，结合当前仓库生成一份 `AGENTS.md`（先出草案给我过目）。

审完草案确认落盘后，该项目即具备专属的硬红线、构建/单测门禁、高危目录清单与活文档同步映射（可参考 [嵌入式示例](../examples/AGENTS.embedded.example.md) 与 [Web/后端示例](../examples/AGENTS.webapp.example.md)）。

---

## 4. 四类典型开发场景实战流程

### 场景 A：常规功能开发 / Bug 修复（80% 日常）
1. **重调研外包**：需要摸排多个文件或调用链时，主控派 `codex-search`（`low`）扫完回传精炼摘要，避免撑爆主控上下文。
2. 主控说明目标、约束与验收方法。需要精确分工时再列出文件。
3. `codex-impl`（`medium`）在原工程中选择相关文件、修改代码、补测试，直接使用工程已有的编译和测试环境。
4. **净室审查**：新开一次性只读 `codex-review`（`medium`）扫 `git diff`，仅报有实证的 `P0/P1`（含明显过度设计与凑数测试拦截），确认无问题返回 `APPROVE` 后立即关窗。
5. **实证交付**：主控亲自跑一遍构建/单测核对原始退出码、对照 `AGENTS.md` 同步活文档（大文档可列要点交 `codex-impl` 落盘再审 diff），经你授权后显式 `git add <paths> && git commit`。

### 场景 B：0→1 新架构 / 不可逆公共接口 / 高危底层改动（20% 硬核）
1. **架构挑刺（冻结接口前）**：主控起草设计/头文件契约后，先开一次性只读 `codex-arch`（`high`）只问 3 个问题（致命硬伤 / 可砍过度设计 / 未来扩展锁死），收敛后再冻结接口。
2. **高危施工**：命中项目 `AGENTS.md` 高危目录（如 DMA/IRQ/锁/鉴权/迁移/核心支付）时，派 `codex-impl-high`（`high`）施工。
3. **高危净室审查**：按本机档位自动走 `codex-review-high`（+ 主控 Gemini 异构终审一眼）或跨厂商 `claude-review`；两轮未收敛时由主控列出代码证据与分歧交你拍板。

### 派工和续发回执

`hc-spawn` 将标签和首条任务一起交给 `hc run --bg`。默认直接使用传入的工程目录，无需 Git、文件清单或回写。Bash 辅助脚本用 Python 3 解析回执。示例假设当前目录为 Caliper 仓库，`fix` 是本次创建的窗口名。

```powershell
.\scripts\hc-spawn.ps1 -Name fix -Cwd $PWD.Path -Template codex-impl -Prompt '修复交接摘要计数并验证'
# 仅在 fix 仍在工作时补充要求
.\scripts\hc-send.ps1 -Guide -Target fix -Message '同时覆盖空列表'
# 上一轮结束后另派任务，等待新的轮次
.\scripts\hc-send.ps1 -Wait -Target fix -Message '复查并列出验证结果'
```

- 同一窗口由一个主控派新任务。`hc-send` 预检发现 `working` 就拒发，`idle` 用 `--if idle` 原子检查。`hc 0.1.23` 不支持 `--if done`，对 `done` 窗口预检后直接发送，若多人同时派发可能串入另一轮。`--wait` / `-Wait` 使用 `hc send --wait`，输出原生 `wait` 对象。收到 `message`、`timeout` 或 `not_started` 时查看返回原因，按需用 `hc wait` 继续等待。
- 补充当前任务用 `hc send --if working fix '同时覆盖空列表'` 或 `hc-send.sh --guide fix '同时覆盖空列表'`。`--guide` 与 `--wait` 互斥。窗口已空闲时原生条件发送会拒绝，成功发送也不代表已采纳。具体引导行为取决于终端内的程序。
- 辅助脚本的 9 表示阻塞或未送达，10 表示条件不符、未确认或等待提前返回，11 表示窗口退出。原生非零退出码直接透传。未确认时先用 `hc read` 查看现场。远端长消息或多行续发可用 `--no-spill` / `-NoSpill` 内联发送。

### 场景 C：多模块并行提速（结合 `hc` 原生原语）
- 文件互不重叠时可并行施工。`--whitelist` / `-Whitelist` 可选，用逗号分隔相对路径，作为任务约定传入提示和标签。在原目录施工时不会强制限制文件写入。
- 主控协调共享配置和构建目录，用 `hc wait --children all` 等待，检查各窗结论与实际差异。交接摘要最多显示 15 条 Git 状态记录，`(+N more)` 表示还有 N 条未列出。
- 只有 `--isolate --whitelist` / `-Isolate -Whitelist` 才准备独立副本，需要 Git 和 Python 3.8+。副本不包含被忽略的依赖和 Git 历史。记录标准错误中的 `CALIPER_SCOPE`，子窗退出后按[副本检查与回写流程](../skills/caliper/references/playbooks.md#4-scoped-writes) 检查并回写。准备失败会停止派工，原目录保持不变。

### 场景 D：疑难 Bug 排错 / 性能优化 / 高不确定性方案 PK
- **疑难 Bug 排错（先查根因再动笔）**：先派只读 `codex-search` / `codex-review` 按 `brief-diagnostics-and-handoff.md` 列假设并拿代码/日志证据定位根因，确认后再派 `codex-impl` 补失败回归用例并做最小修复，杜绝“猜一版改改看”。
- **性能/内存/时序优化（单变量爬山）**：先锁单一客观指标并采集基线，每次只改一个变量、无实测提升立即回滚；交付时同口径复测前后数字，并显式解释异常波动或测量局限。
- **高不确定性方案选型（Arena 双窗盲测 PK）**：按 `brief-reviewer.md` 的 Arena 简报同时开 2 个只读窗（可跨厂商）独立给方案与风险评估，主控按改动面/风险/实测指标拍板胜出方案后立即关闭双窗再施工。
- **去噪与验证升维**：净室审查同步执行 4 项 **Deslop 去噪拦截**（静默吞异常 `try/catch`、废话注释、单次封装与无关格式化、mock 掉被测主体的凑数测试）；若某项目同类 `UNVERIFIED` 连续出现 ≥ 2 次，在收尾体检时直接提议将其固化为可复跑验证脚本写入项目 `AGENTS.md`。

### 场景 E：极小改动（1~2 行必过修改）
- 不必大动干戈开窗：主控窗直接修改并跑构建/单测核验；
- 一旦发现需要多轮编译试错或波及多文件，立刻转派 `codex-impl` 闭环，避免污染常驻主控上下文。

---

## 5. Herdr 子会话与分屏盯屏控制

Herdr 原生支持两种视图形态，且运行中可随时无损互转：

1. **主对话下的子会话（本 Kit 默认）**：`hc run --bg` 拉起的终端自动挂在父会话下面，不抢主屏幕空间，侧栏实时显示 `working / done / blocked`。
2. **拉出来实时分屏盯屏**：想亲眼看某个子窗（如 `t12` 或名称 `impl-spi`）怎么写代码时，让主控执行或在终端运行：
   ```bash
   herdr-app do terminal.keep --terminal <id-or-name> --place right   # 也支持 down / tab
   ```
3. **看完收回去（不中断进程）**：
   ```bash
   herdr-app do terminal.park --terminal <id-or-name>
   ```

---

## 6. 思考档位选型与省额口诀

基于多轮真实代码与并发/硬件缺陷基准测试，各模型甜点档位如下：

| 角色 / 模型 | 推荐档位 | 适用场景 | 避坑红线 |
|---|---|---|---|
| **主控（Gemini 4 Neon）** | 调度/门禁 **`low`** · 讨论 `medium` · 架构/契约 `high` | 定方案、定契约、拆白名单、高危终审、终验签核 | 勿全程挂 `high` 干派单杂活；**禁 `xhigh`**；每阶段收尾建议 `/compact` |
| **主力（`gpt-6.3-astra`）** | 扫库 **`low`** · 日常写/审 **`medium`** · 硬坑/挑刺/高危 **`high`** | 承担 85%~90% 扫库、编码、单测、文档落盘与净室审查 | **全线禁 `xhigh`**（慢且易添吹毛求疵） |
| **机械搬砖（`gpt-6.2-sol`）** | **仅限 `low`** | 廉价大批量模板化改写、单文件快整理 | **严禁升 `medium/high/xhigh`**（耗时暴涨且全面弱于 `astra`） |
| **可选跨厂审（`Claude` / `Hydrogen`）** | `claude` `medium` / `hydrogen` `high` | 高危路径跨厂商异构复核 | 均走只读 `plan` 模式，禁 `xhigh` |
| **可选兼容（`grok-4.7`）** | **仅限 `low`** | 极低频离线第三厂盲审 | 实测耗时 ~2~3 分钟，**禁 `medium/high`** |

> **轻主控省额原则**：让主控只亲读核心契约、规范与 `AGENTS.md`；多文件扫库甩 `codex-search`，编译试错与大段活文档改写甩 `codex-impl`，主控只收精炼结论并审 diff / 退出码。

---

## 7. 高频实战口令速查表（直接复制发给主控）

| 想要做什么 | 直接对主控说 |
|---|---|
| 首次验通开窗 | `用 codex-search 扫一下本仓库的构建与测试命令并回报` |
| 生成项目规则（嵌入式） | `按 caliper 的嵌入式模板，结合当前仓库生成 AGENTS.md（先出草案给我过目）` |
| 生成项目规则（通用） | `按 caliper 的通用模板，结合当前仓库生成 AGENTS.md（先出草案给我过目）` |
| 正式功能开发 | `按 caliper 多模型流程实现 <需求>：先出接口/文件白名单方案给我确认，再派 codex-impl 施工并走净室审查` |
| 0→1 重大架构 | `先起草 <模块> 架构与接口草案，用 codex-arch 做 1 轮 3 问挑刺后再给我拍板` |
| 并行多模块开发 | `把 <模块A> 和 <模块B> 拆成互斥白名单，并行开 2 个 codex-impl 施工，共享配置最后你统一收口构建` |
| 高危改动复核 | `本次改动命中高危路径，完工后走高危净室审查，实跑构建和单测后再汇报` |
| 分屏实时盯屏 | `把当前正在跑的 codex-impl 子会话用 terminal.keep 分屏放到右侧` |
| 委派同步大文档 | `核对 git diff --name-only 命中的活文档，定出修改要点后白名单派 codex-impl 落盘，你审完 diff 再汇报` |
| 疑难 Bug 根因诊断 | `先用 codex-search 按只读诊断简报列假设并拿代码/日志证据定位 <现象> 根因，确认后再开施工窗最小修复` |
| 改前爆炸半径预查 | `改 <接口/配置> 前先派 codex-search 扫一遍所有下游调用方、实际构建链接路径和关联测试，再定白名单` |
| 方案双窗盲测 PK | `这个问题有多种路线，按 Arena 简报同时开 2 个只读窗独立给方案和风险对比，你按客观指标拍板后再施工` |
| 性能/资源优化验收 | `按单变量爬山推进 <优化项>：每次只改一个点，无提升即回滚，最后按同口径对比前后基线并解释异常波动` |
| 中途原则纠偏 | `先审前提（Attack the Premise）/ 先减后加（Subtract Before You Add）/ 做一次 Deslop 去噪检查` |
| 阶段末换清爽主控 | `用 hc-handoff 自动采集当前分支/HEAD/存活子窗并生成 15 行交接快照（加 -OpenTab 直接开新主控窗接棒）` |
| 阶段收尾体检 | `本阶段已验收，按 caliper 有界自纠正规则做一次规则体检（没踩坑就跳过）` |

---

## 8. 进阶：手动启用 `agy-hydrogen-review` 与团队二次维护

### 8.1 启用可选模板 `agy-hydrogen-review`（适用于有 Gemini 4 Hydrogen 权限的用户）
公开安装默认不强依赖 `gemini-4-hydrogen-high`。如果你本机 Antigravity 具备 Hydrogen 权限，可手动复制仓库中的可选模板获得约 30~80 秒、零弹窗的跨厂商高危快审：

```powershell
# Windows（在本地克隆目录执行）
Copy-Item .\herdr-templates\agy-hydrogen-review.md "$env:APPDATA\herdr-core\templates\agy-hydrogen-review.md" -Force
hc templates
```
```bash
# macOS / Linux
cp ./herdr-templates/agy-hydrogen-review.md "$HOME/.config/herdr-core/templates/agy-hydrogen-review.md"
hc templates
```

> **为什么 `agy-hydrogen-review` 窗口里会显示 `/plan`？**  
> `agy` 只有 `plan` 模式能在权限层硬性禁止写入文件（对应 Codex 的 `--sandbox read-only`），因此模板刻意以 `--mode plan` 启动作为只读净室审查员，并非误切规划模式。使用时由主控把 `git diff` 内联或写入临时 `.diff` 文件传给它，模板会禁掉全部 Shell 调用，从而做到 **0 权限弹窗**；主控等其完成后用 `hc read` 读取结论即可。
>
> **关于 `settings.json` 生效时机**：若通过安装向导启用了 Antigravity 动态标题同步或 `hc` 白名单，**已打开的旧 `agy` 会话需 `/exit` 重进一次**（或新开会话）才会加载新配置。

### 8.2 Fork 后的团队规范维护与防泄密门禁
```bash
# 启用 pre-commit / pre-push 双钩子（自动跑脱敏 + 完整性 + .ps1 纯 ASCII 校验）
git config core.hooksPath .githooks

# 可选：在仓库根创建 .sanitize-blocklist.local（已被 .gitignore 忽略）
# 每行写 1 个内部词或 re:<正则>，提交/推送前自动拦截泄密

# 手动全量门禁体检
python scripts/check_kit_integrity.py
python scripts/check_sanitize.py --all --check-git-author
```

---

## 9. Herdr 只读协作摘要

首次安装默认关闭 UI，升级沿用已保存的选择。关闭或不安装 UI 时，派工、审查、验收和 `hc-handoff` 继续独立工作。

- **状态栏与侧栏** 只显示当前主控及可确认归属的子窗。遇到阻塞先查看对应窗口。角色、档位和文件范围来自派工标签，范围仅表示任务分工。Herdr 的 `done` 在查看后可能变为 `idle`，两者均不能证明审查通过。
- **导航** 支持查看子窗和预览代码行或简报。文件和变更沿用 Herdr 原生视图。运行测试、暂存、停止、清理和交接仍由主控或原工具负责。
- **审查与验收** 只显示主控上报的快照。结果只对应记录时间和当次运行，不保证当前代码仍然通过。没有上报时，窗口观察仍然可用。旧的 `.caliper/pipeline.json` 和 `<git-dir>/caliper-run.json` 保留在原处，新面板不再读取。

### 安装与切换布局
```powershell
# Windows：安装/升级时启用 Herdr UI
.\install.ps1 -InstallHerdrUI

# 切换到 Caliper 专属布局（随时可在 Settings > Look 调整宽度与开关）
herdr-app do layout.switch --name caliper
```
```bash
# macOS / Linux
./install.sh --install-herdr-ui
herdr-app do layout.switch --name caliper
```

每个 `HERDR_APP_HOME` 单独保存 `.caliper-ui.sha256` 安装清单。旧版没有清单的用户，首次迁移请在原安装目录明确执行上面的启用命令，安装器只接管哈希匹配的原版文件。已修改的文件会保留并提示，需先核对提示再切换布局。没有清单时直接关闭或卸载不会删除旧文件。

如果要关闭，先在 Herdr 里切回常用布局，再运行 `./install.sh --no-herdr-ui` 或 `.\install.ps1 -NoHerdrUI`。也可在安装时设置 `CALIPER_HERDR_UI=1` 或 `0` 明确选择。

### 主控上报与清理

可选上报需要 Git、Python 3.8+ 和主控终端的 `HC_TERMINAL_ID`。在目标工作树运行，Windows 使用 `python`，Unix 使用 `python3`。只读任务跳过上报。下面是命令格式示例，实际使用时用本轮任务标识和已核实的结果替换示例值。

```bash
report="$HOME/.agents/skills/caliper/scripts/hc-report.py"
python3 "$report" --run-id rx-42 --goal '修复接收溢出' --stage '开发'
python3 "$report" --run-id rx-42 --goal '修复接收溢出' --stage '交付' \
  --review APPROVE 0 0 --gate '主机测试' 0 'ctest 32/32' --gate '板上验证' '?' '未连接设备'
# 取消本轮任务时可清理当前记录
python3 "$report" --run-id rx-42 --clear
```

侧栏和状态栏可见时各自每 15 秒读取一次记录。首次定位工作树使用 `git rev-parse --absolute-git-dir`。面板不会执行项目命令，也不调用 `git status`。预览只接受来源目录内的规范文本路径或对应会话的简报。Herdr 未提供解析文件实际路径的接口，不能识别全部符号链接目标，请仅预览可信工程中的文件。

每次上报完整替换 `<git-dir>/caliper-runs/<编码后的主控地址>.json`，未传的结果同时清空。每个主控顺序执行，一轮一个 `run-id`，并行任务使用独立主控。新一轮开始先发布新目标，修改代码后移除旧验证记录。仅上报简短摘要，避免敏感信息。面板忽略超过 30 分钟的报告，过期不会自动删除磁盘文件。已交付的证据仍以项目验收记录为准。
