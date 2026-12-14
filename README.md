# Herdr Multi-Model Dev Kit

一套面向 **Herdr APP (`hc`) + Antigravity + Codex + Grok** 的轻量多模型工程协作工具包：  
**全局纯净骨架 + 项目薄配置 + 净室只读审查 + 客观门禁 + 文档同轮闭环 + 有界自纠正**。

---

## 一、架构总览

```text
【全局层 · 本工具包安装 · 跨项目共享零污染】
├─ ~/.agents/skills/hc-multi-model-dev/
│   ├─ SKILL.md                           # 协作骨架、档位、净室审查、文档闭环与自纠正
│   └─ references/                        # 施工/审查/挑刺简报 + 通用/嵌入式 AGENTS.md 模板
└─ Herdr 6 个全局模板（codex-impl / codex-impl-high / codex-review / codex-arch / grok-review / codex-search）

        ▲ 组合叠加（冲突时：项目规则 > 全局默认，项目坑永不污染全局）

【项目层 · 每个仓库根目录 1 份 AGENTS.md（~25~40 行）】
└─ 只放本项目 4 样专属信息：硬红线（≤15 条）· 真实构建/测试门禁 · 高危目录 · 文档同步映射
```

### Herdr 窗口、模型与思考档位分工

| 窗口角色 | 生命周期 | Herdr 模板 | 默认模型与思考档位 | 职责边界 |
|---|---|---|---|---|
| **主控与门禁** | 常驻（1 个） | Antigravity 主会话 | `Gemini 4 Neon`<br>架构 `high` · 门禁/交付 `low~medium` | 读全库与文档、定契约、拆白名单、跑真实构建/单测、同步活文档、签核提交 |
| **并行只读调研** | 一次性 | `codex-search`（或原生 `research flash`） | `gpt-6.2-sol` (`low` · Fast) | 2~4 路并行低档扫代码/引用/活文档漂移，快速收齐素材回传主控 |
| **关键架构挑刺** | 一次性（用完即关） | `codex-arch` | `gpt-6.3-astra` (`high` · Fast · 只读) | 仅 **0→1 架构或不可逆接口冻结前** 启用，只问 3 点（硬伤 / 可砍过度设计 / 扩展锁死） |
| **主力施工** | 按任务开（可并行 2~3 窗） | `codex-impl` / `codex-impl-high` | `gpt-6.3-astra` (Fast)<br>80% 日常 `medium` · 20% 硬坑 `high` | 白名单内改代码 + 补测试；遇阻即停不绕路；并行窗禁碰共享工程配置与构建目录 |
| **净室只读审查** | 一次性（用完即关） | 常规：`codex-review`<br>高危：`grok-review` | 常规 `gpt-6.3-astra` (`medium` · Fast)<br>高危 `grok-4.7` (`medium` · 无记忆 `plan`) | 极小改动免审；常规单路净室审；高危切异构审；**审查禁开 `xhigh`，只报有实证的 P0/P1** |

---

## 二、支持 4 种设备组合（安装向导自动检测推荐）

无论你只有 GPT，还是 Gemini + GPT，或是三家全齐，安装脚本都会自动检测本机已装 CLI 并引导选择对应档位（不会安装本机没有的无效模板）：

| 档位 ID | 设备已有工具 | 自动安装的审查组合 |
|---|---|---|
| **`grok`** | Antigravity + Codex + Grok | 常规 `codex-review` + 高危跨厂商 `grok-review` |
| **`claude`** | Antigravity + Codex + Claude Code | 常规 `codex-review` + 高危跨厂商 `claude-review` |
| **`gemini-gpt`** | 仅 Antigravity (Gemini) + Codex (GPT) | 常规 `codex-review` + 高危用 Antigravity 新开只读子代理（Gemini 异构）+ `codex-review-high` |
| **`gpt-only`** | 仅 Codex (GPT) | 常规 `codex-review` + 高危用全新只读 `codex-review-high`（`high` 档，禁 `xhigh`） |

> **Codex Fast 模式（可选）**：在个人 `~/.codex/config.toml` 中加入 `service_tier = "priority"` 即可启用 Fast；所有模板均已显式传入 `-c model_reasoning_effort=...`，不会误继承本机默认 `xhigh`；安装向导也支持交互自定义模型名。

---

## 三、引导式一键安装

### Windows（PowerShell）

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install.ps1
```

向导会自动完成 4 步：
1. **自动检测**本机 `hc` / `codex` / `antigravity` / `grok` / `claude` 并高亮推荐档位；
2. **引导选择组合档位**（直接回车即采用推荐项，也可按需自定义 Codex 模型名）；
3. **精准写入** `~/.agents/skills/hc-multi-model-dev/`（附带本机档位绑定）与 `%APPDATA%\herdr-core\templates\`；
4. **自动检查 Windows `sh.exe` PATH**（缺失时交互询问是否一键加入用户 PATH）与 `hc templates` 校验。

也支持老手/脚本一键非交互安装：
```powershell
.\install.ps1 -Profile gemini-gpt -NonInteractive -FixPath
```

### macOS / Linux

```bash
chmod +x ./install.sh
./install.sh
# 或非交互指定档位：
# ./install.sh --profile gemini-gpt --yes
```

- 将 Skill 安装到 `~/.agents/skills/hc-multi-model-dev/`；
- 将匹配档位的 Herdr 模板安装到 `~/.config/herdr-core/templates/`。

---

## 四、新项目 1 分钟上手

1. **生成项目 `AGENTS.md`**：在 Herdr 中打开目标仓库启动 Antigravity 主控窗，直接输入：
   - 嵌入式项目：
     > 按 `hc-multi-model-dev` 的嵌入式模板，结合当前仓库生成一份 `AGENTS.md`（先出草案给我过目）。
   - 通用项目（后端/前端/工具等）：
     > 按 `hc-multi-model-dev` 的通用模板，结合当前仓库生成一份 `AGENTS.md`（先出草案给我过目）。
2. **按需触发多模型协作**：
   - 极小修改/只读解释：主控窗直接完成；
   - 正式功能/重构：说“按 `hc-multi-model-dev` 多模型流程推进”（0→1 大设计加一句“先用 `codex-arch` 挑刺架构再施工”）；
   - 并行加速：白名单不重叠的独立模块可并行开 2~3 个 `codex-impl` 施工窗，共享工程文件由主控窗统一收口；多方向摸排可并行开 2~4 路只读搜索。
3. **文档防漂移与有界自纠正**：
   - 在项目 `AGENTS.md` 写明 3~5 行“代码路径 → 必更活文档”映射，主控窗交付前自动同轮增量同步；
   - 发生真实返工、人工纠偏或里程碑收尾时，主控窗会自动做一次有界体检（项目坑留本项目 `AGENTS.md`，通用流程坑脱敏提议进全局），先删合后增，附简短 Diff 经你确认后落盘。

---

## 五、常见问题（Windows 实测避坑）

- **`hc run <template>` 报 `cannot start "sh": sh: not found on PATH`**：  
  执行 `.\install.ps1 -FixPath`（将 Git 的 `usr\bin` 加入用户 `PATH`），或临时直接用 `hc run --bg --name <name> --cwd <repo> -- codex ...` 直启。
- **Codex 模板启动后停在 `idle`（`first_message.started == false`）**：  
  多行粘贴末尾回车被 TUI 吞掉，执行 `hc keys <pane> enter` 即可立即开始；全局 `SKILL.md` 已内置该恢复指令。
- **只读与清理**：  
  所有一次性挑刺/审查窗收完结果后及时 `hc kill <pane> && hc rm <pane>`，避免残留空闲窗口。

---

## 六、内置脱敏门禁（每次提交/推送前自动拦截敏感信息）

本仓库内置 [scripts/check_sanitize.py](scripts/check_sanitize.py)，默认拦截：个人主目录路径、非系统盘本地路径、API Key/私钥、私网 Git 地址/内网 IP、禁止入库的本地配置文件（`.env`、`config.toml`、`*.local.*`）及本地私密词表。

```bash
# 1. 启用本仓库预置的 pre-commit 与 pre-push 门禁钩子
git config core.hooksPath .githooks

# 2. （可选）在本机新建被 .gitignore 忽略的个人/公司敏感词表（每行 1 个词，永不入库）
# .sanitize-blocklist.local

# 3. 手动全量扫描
python scripts/check_sanitize.py --all --check-git-author
```

