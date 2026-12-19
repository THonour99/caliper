---
name: caliper-init
description: "为当前仓库只读体检并起草或优化符合 AGENTS.md 规范的项目规则（/caliper-init, $caliper-init）。新项目接入 Caliper、初始化 AGENTS.md 或审计已有 AGENTS.md 时使用；先展示草案经用户确认再写入。"
---

# Caliper Init · 项目 `AGENTS.md` 初始化与体检

目标：为当前仓库生成一份**精简、可验证、跨 Agent 通用**的 `AGENTS.md`（或对已有 `AGENTS.md` 做最小增量体检），让后续 `agy` / `codex` 与 Caliper 协作有清晰门禁与边界。

## 1. 只读勘察（严禁修改文件、不运行构建或破坏性命令）

按需检查当前仓库的实际文件，只记录有源码/配置依据的事实：

1. **项目类型与核心入口**：查看根目录文件、构建/包管理配置（如 `package.json`、`pyproject.toml`、`Cargo.toml`、`go.mod`、`CMakeLists.txt`、`Makefile`、`*.uvprojx`、`*.ioc`、`platformio.ini`）与 CI 配置（如 `.github/workflows/`）。判断属于**通用工程**还是**嵌入式/固件工程**。
2. **已有规则与专项 Skill**：检查根/子目录及 `$CODEX_HOME`（未设时回退到 `~/.codex/`）是否已有 `AGENTS.override.md`、`AGENTS.md`、`CLAUDE.md`、`GEMINI.md`、`.agents/skills/`、`.gitignore` 以及 `git ls-files AGENTS.md`（确认仓库约定跟踪还是忽略 `AGENTS.md`；在 Codex 中，同目录非空 `AGENTS.override.md` 会直接覆盖 `AGENTS.md`）。
3. **高风险路径与活文档**：定位鉴权/支付/迁移/并发核心，或嵌入式中的启动/时钟/DMA/IRQ/链接脚本/Bootloader/安全状态机；仅记录真实存在的架构文档、接口文档或变更日志。

若为多栈 Monorepo，只在根目录写全仓规则；仅当子目录拥有独立技术栈与测试入口时，才建议额外建立嵌套 `<subdir>/AGENTS.md`。

## 2. 起草或体检（遵循 `AGENTS.md` 开放规范）

参考 [起步模板](../caliper/references/agents-templates.md) 选择通用或嵌入式结构，并遵守以下硬质量标准：

- **篇幅克制**：纯 Markdown（无需 frontmatter，UTF-8 无 BOM），目标 **40–100 行**、硬上限 **<= 150 行且 <= 12 KB**（留足余量，远低于 Codex 32 KiB 与 Antigravity 24 KB 预算）；不抄写 README 介绍、目录树清单或通用语言常识。
- **只写“非显而易见且已核实”的约束**：每条构建/测试/静态检查命令与路径必须对应仓库实有文件；门禁须写明适用范围（局部改动跑对应检查，交付前跑全部适用门禁），避免微小改动机械重跑全套测试；优先引用已有 lint/typecheck/hook/CI 脚本，不写通用代码风格散文；无法从仓库核实的项放在摘要的 `TODO（待确认）` 中或直接省略，**严禁编造命令、脚本名或路径**。
- **跨 Agent 通用且严禁混入本机全局偏好**：所有规则（含提交信息格式、语种、协作约定）必须来自当前仓库本身（源码、配置、CI、文档或 `git log`）；**切勿将 `~/.codex/AGENTS.md`、`~/.gemini/GEMINI.md` 等本机全局个人习惯抄写入项目 `AGENTS.md`**，也不要耦合特定编排器角色（如 `Coordinator`、`caliper`）或易过期的模型/模板名。
- **授权与硬停顿边界清晰**：不要写泛化的“修改任何代码前先询问”禁令，避免触发审批停顿循环；明确的开发/修复请求在授权范围内直接完成修改与对应验证，仅对只读/分析请求及不可逆或外部副作用动作（`git commit/push`、生产迁移、刷写实机、破坏性操作、扩大范围）设显式硬停顿。
- **硬红线 `<= 15` 条**：只保留可验证的项目级红线（架构分层、契约/ABI 兼容、安全/实时性、工具链兼容、不可越权动作），清掉模板中的 `<占位符>`。
- **零敏感泄露与兼容既有资产**：严禁写入本机绝对用户路径（如 `C:\Users\<user>`、`/Users/<user>`、`/home/<user>`）、私网 IP、密钥或未脱敏路径；引用项目已有 Skill 路径与触发条件，不重复抄写其正文。
- **已有 `AGENTS.md` 时进入体检模式**：不推倒重写，先核对过时命令、失效路径、重复/膨胀散文风格规则、泛化“改前先问”审批规则、无条件全量测试指令或缺失门禁，只给出最小增量精简/修改方案（可脚本化的规则优先指向现有 lint/hook）。

## 3. 交付草案并等待确认

输出以下三部分，**等待用户明确确认后再写入或修改 `AGENTS.md`**：

1. **依据摘要**：列出核实出的项目类型、构建/测试命令及对应源码位置、已检测到的 `AGENTS.override.md` 覆盖提醒（如有），以及待用户补充的 `TODO` 项（含 `AGENTS.md` 是否入 Git 的建议）。
2. **规范自检**：简要确认行数、硬红线条数、是否含未核实命令/占位符/敏感路径/本机全局偏好泄露。
3. **完整草案**（或已有文件的最小 diff）：直接展示最终 Markdown 内容，询问用户是否按此写入或需调整。

> 若用户顺带询问本机 Herdr 模板或模型配置，仅提示运行 `hc templates` 核对并通过安装器 `-Reconfigure` / `--reconfigure` 调整，不要直接手改受管模板文件。
