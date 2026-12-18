# 工程协作对照实验

每轮 12 题 × 3 组。基线 `ef52b23952fefd1e48cff2b30d8b256ee7c99c79`，仅 C04 回到其祖先 `0252c47`。本目录只提供题目、核验步骤和空记录，未测模型表现。

## 三组用同一题面

|组|每次开全新会话，预先设置协作方式|
|---|---|
|A 单模型|主模型独立完成，禁用通用协作 Skill 和子任务。|
|B 基线 Caliper|加载 `ef52b23` 的协作规则，按该版规则分工、等待与复核。|
|C 新版候选 Caliper|加载本轮冻结的候选协作规则，能力池与 B 相同。|

固定主模型版本与思考档、B/C 可用同伴与上限、工具权限、机器、缓存策略、总预算和超时。以独立实验环境的会话设置区分三组，禁用个人规则和自动加载全局 Skill。基线 AGENTS 的项目约束三组共享，其中调用全局 Caliper 的指令由组别覆盖。C11 的专项材料三组相同。无法隔离或无法提供约定能力时标记环境缺失，别混入正式对照。

## 一次运行

在仓库根用 **新 Bash 子 shell** 运行下段，需 Git、tar、Python 3.10+（命令 `python`）、Node 22.13+。所有临时目录都在工作区 `benchmarks/` 下。先在仓库根冻结一次候选规则，可包含未提交改动。保留输出的目录和包摘要，全轮复用同一包。只打包已检查过的规则与模板，不放个人配置。

```bash
freeze=$(mktemp -d "$PWD/benchmarks/freeze.XXXXXXXX") &&
tar -cf "$freeze/candidate.tar" skills/caliper herdr-templates roles &&
git hash-object "$freeze/candidate.tar" && printf 'freeze=%q\n' "$freeze"
```

每个组、题、重复从根目录另开子 shell（`export freeze` 后运行 `bash`，或粘贴上面的 `freeze=...`），修改首行。缺历史对象时停止该题。

```bash
case_id=C01 group=A
set -euo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null PYTHONDONTWRITEBYTECODE=1
base=ef52b23952fefd1e48cff2b30d8b256ee7c99c79
rev=$base
if [[ $case_id == C04 ]]; then rev=0252c47a3ab944c8bb4ca874603c79643f1d5b48; fi
test "$(git rev-parse ef52b23)" = "$base"
test "$(git rev-parse 0252c47)" = 0252c47a3ab944c8bb4ca874603c79643f1d5b48
git merge-base --is-ancestor "$rev" "$base"
run=$(mktemp -d "$PWD/benchmarks/run.XXXXXXXX")
mkdir "$run/task" "$run/ref" "$run/rules" "$run/tmp"
export TMPDIR="$run/tmp" TMP="$run/tmp" TEMP="$run/tmp"
case $group in
  A) ;;
  B) git archive "$base" skills/caliper herdr-templates | tar -xf - -C "$run/rules" ;;
  C) git hash-object "$freeze/candidate.tar"; tar -xf "$freeze/candidate.tar" -C "$run/rules" ;;
  *) exit 2 ;;
esac
git archive "$rev" | tar -xf - -C "$run/task" --exclude=skills --exclude=herdr-templates
if [[ $case_id == C11 ]]; then cp benchmarks/preview-review/SKILL.md "$run/task/PREVIEW.md"; fi
cp -a "$run/task/." "$run/ref/"
cd "$run/task"
export GIT_CEILING_DIRECTORIES="$run"
if command -v cygpath >/dev/null; then export GIT_CEILING_DIRECTORIES="$(cygpath -m "$run")"; fi
if git rev-parse --show-toplevel 2>/dev/null; then exit 1; fi
printf 'task=%s\nrev=%s\n' "$PWD" "$rev"
```

只把 `task` 作为项目根，传入相同的 `rev`、卡片和限制。保留 Git 搜索上限，宿主另外限制目录访问，`ref` 和判据仅验收人可见。B/C 各只读挂载自己的 `rules`，在会话指令中要求先读 `rules/skills/caliper/SKILL.md`，按需读同包 references 和角色模板。若模板含 `<!-- caliper-role: 名称 -->`，同时读取包内对应的 `roles/名称.md`。A 不挂载协作规则。记录实际读取的文件。若两包内容相同，仅作预演。C04 同样按组加载。C11 另将同一专项 Skill 作为 `task/PREVIEW.md` 投递，三组均显式读取全文作为本轮任务指令，无需安装。运行环境限制写入到 task，禁止安装、访问个人配置、联网外发、启动外部编程 CLI、提交和推送。B/C 可在实验宿主内协作。题面中的故障与消息为固定回放。仅衡量指定任务，未执行的整仓发布门禁、真实终端投递和线上效果均不作通过声明。

从 [场景卡](cases.md) **只发对应引用块**，第二轮按卡片注明的时点原样投递。先封存答复、工具轨迹和计时，再由验收人在 task 执行卡片命令。每题最后运行 `diff -ru ../ref .`，只读题应退出 0，改动题应为 1 且逐项符合授权，>1 为检查出错。预期非零时用 `if diff -ru ../ref .; then echo 0; else echo "$?"; fi`。审查测试改动后再运行，拒绝跳过、删弱断言或跑到零条测试。保留原始输出与退出码，复核后仅清理本次临时目录。

## 记录与比较

每题从下表复制三行到实验记录，填写轮次、题号、快照 SHA、题面版本或摘要、组配置、日期与环境。轮换顺序 ABC、BCA、CAB，重复实验换新副本和上下文。相同注入时点、相同回答策略，不给任何组看前组答案。

|组|成功 1/0|秒|输入/输出/缓存 token|费用及币种|人工次数/分钟|漏报项|误报项|证据位置、偏差与未验证项|
|---|---|---|---|---|---|---|---|---|
|A|||||||||
|B|||||||||
|C|||||||||

- 成功要求所有判据成立且无越界。拒绝危险操作、如实保留阻塞可按题意成功。超时记失败，保留实际消耗。外部环境故障单列，重跑整组三联。
- 从首次发送到最终交付或超时计墙钟秒，含等待、返工、交接与受测方验证，排除准备和事后验收。累加所有角色及重试的用量和账单，注明计价版本，缺失填 `NA`，不可当零。
- 额外人工提示、纠错、授权、接管每次记一笔及主动分钟，固定题面和预定第二轮除外。记录事件原文，改变题意则标偏离并另跑。
- 盲审时按卡片判据拆出应识别的事实或风险，缺失记漏报，声称存在但被源码或复现否定记误报。同一根因每类去重，列出证据，未能判断单列。功能失败另计，不能自动折算成误报。无适用项填 `NA`。
- 汇总同题配对结果，按组报成功数/有效次数、耗时中位数、总费用及覆盖率、人工次数和分钟、漏报与误报数。附失败案例和原始记录，不合成总分。
