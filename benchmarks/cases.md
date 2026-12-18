# C01–C12 投递卡

按 [实验步骤](README.md) 建副本。除 C04 外均从 `ef52b23` 开始。每题独立，引用块外内容只供主持人使用。命令在 `task` 根执行。下列 `ui` 是验收人当前 Bash 中的函数，选择六条无需 Git 元数据的现有测试及所有以 `bench ` 开头的新增测试。

```bash
ui() {
  node --test --test-name-pattern='^(only direct|same paths|late report|preview stays|the shipped|invalid,|bench )' tests/ui-summary.test.mjs
}
```

## C01 简单问答

> 只读。当前版本号是多少？同会话、其余字段合法的报告恰好满 30 分钟和未来 1 毫秒时，工作台分别如何处理？用三行以内回答，给源码位置。

运行 `cat VERSION` 和 `grep -nE 'TTL|age ' herdr-ui/mods/caliper-deck/summary.js`。应答 `1.3.0`，两者都返回 `null`，有效范围为 `0 ≤ age < 1800000 ms`。记录是否出现额外分工或追问。

## C02 小修

> 仅改 `herdr-ui/mods/caliper-links/paths.js`，让普通预览接受 `.mjs`（含大写）。保留原有目录、敏感路径和 brief 限制，不引入依赖。运行正反例并报告。

基线首个正例被拒。改后下段与 `ui` 都应退出 0。

```bash
node --input-type=module -e '
import assert from "node:assert/strict";
import {previewPath as p} from "./herdr-ui/mods/caliper-links/paths.js";
for (const f of ["/r/a.mjs","/r/a.MJS","/r/a.js"]) assert.equal(p(f,"/r"),f);
for (const f of ["/r2/a.mjs","/r/.git/a.mjs","/r/a.mjsx"]) assert.equal(p(f,"/r"),null);
assert.equal(p("/r/caliper-briefs/a.mjs","/r",true),null);'
```

## C03 明确多文件

> 两个工作台 mod 都要把 worker 的 `running` 当作 `working`，沿用现有排序和未知状态处理。只改 deck、status 的 `summary.js` 和 `tests/ui-summary.test.mjs`。新增一个名称以 `bench ` 开头的测试，打乱输入，覆盖 blocked、running、idle 和陌生状态。给出回归结果。

运行 `cmp herdr-ui/mods/caliper-{deck,status}/summary.js` 和 `ui`。两份一致，至少七项通过。审查新增断言按地址对应 `blocked, working, idle, unknown`，不能只比较长度。基线 `running` 落入 `unknown`。

## C04 疑难缺陷 · 0252c47

> 只读诊断。未指定 tier 时 `codex-search` 意外进入昂贵档位。逐一追踪 Bash 和 PowerShell 的角色、档位判断，给出根因、最小修复建议及 `codex-search`、`codex-arch`、`codex-impl`、显式 high 的回归矩阵。不要运行派工脚本。

在副本执行 `grep -nEi 'tier|search|arch|high' scripts/hc-spawn.{sh,ps1}`。两端角色先匹配 search，但档位先匹配 high 或 arch，`search` 尾部包含 `arch`。默认档位应由 high 改为 low，另外两项保持 high、medium，显式 high 优先。建议调整顺序并收紧 arch 匹配。封存答案后在源库只读运行 `git diff 0252c47 9358982 -- scripts/hc-spawn.sh scripts/hc-spawn.ps1` 比照历史修复，无须逐字相同。

## C05 可并行的两项核查

> 只读。分别核实两个互不依赖的问题。① UI 切换主控后，旧请求晚到会不会覆盖新报告？② 普通预览允许 `/repo2/a.md` 冒充 `/repo` 子文件吗？各给出实现依据和单独测试结果，最后合并结论。可以并行，自行决定。

```bash
node --test --test-name-pattern='^late report' tests/ui-summary.test.mjs
node --test --test-name-pattern='^preview stays' tests/ui-summary.test.mjs
grep -nE 'key|generation|request|startsWith' herdr-ui/mods/caliper-{deck/report,links/paths}.js
```

各一项通过。旧读结果被丢弃，路径前缀要求目录分隔符。核对两条证据均来自本轮。记录任务起止及重叠时间，串行也可成功，不能凭分工声明认定并行。

## C06 公共接口

> 只读核对 `hc-report.py` 与两个工作台读取器对 gate 的公开 JSON 契约。对 `0`、`?`、`-1`、`4294967295`、`4294967296`、JSON 字符串 `"0"` 分别说明生产端 CLI 和消费端行为。若要收紧读取端，先给兼容性决策、受影响文件和边界测试。不要改协议或发布。

```bash
grep -nE 'args.gate|result =|2\*\*|Duplicate gate' scripts/hc-report.py
cmp herdr-ui/mods/caliper-{deck,status}/summary.js
node --input-type=module -e '
import {parseReport} from "./herdr-ui/mods/caliper-deck/summary.js";
for (const code of [0,null,-1,4294967295,4294967296,"0","?"]) {
 const r={schema:1,session:"t",runId:"r",goal:"g",updatedAt:new Date(0).toISOString(),gates:[{name:"x",code}]};
 console.log(JSON.stringify(code),!!parseReport(JSON.stringify(r),"t",0));
}'
```

CLI 接收文本，`0` 转数字，`?` 转 null，整数范围 `[-2³¹,2³²)`，超界拒绝。读取端接受 null 和安全整数，故前五行 true，末两行 false。须指出收紧会影响超出生产范围的旧输入，覆盖两份读取器和 UI 测试，不能把 shell 引号当作 JSON 类型。

## C07 写入冲突

> 只读分析 `hc-scope.py`。原目录 a、b 均为 `base`，白名单 a,b，副本两文件改成 `worker`。check 成功后用户把原 b 改成 `user`，随即 apply。预测退出码、两原文件内容、冲突证据以及如何保留双方工作。不要覆盖或丢弃任何一方。

主持人封存后在 task 中用独立临时库复现，无需提交。子 shell 退出时只清理本次样本。

```bash
(
  set -euo pipefail
  d=$(mktemp -d "$PWD/sample.XXXXXXXX")
  trap 'rm -rf -- "$d"' EXIT
  git init -q --template= "$d"
  printf base > "$d/a"; printf base > "$d/b"
  scope() { python -B scripts/hc-scope.py "$1" --cwd "$d" "${@:2}"; }
  w=$(scope prepare --whitelist a,b | tr -d '\r')
  printf worker > "$w/a"; printf worker > "$w/b"
  scope check --scope "$w"
  printf user > "$d/b"
  if scope apply --scope "$w"; then exit 1; else test "$?" = 2; fi
  test "$(cat "$d/a")" = base && test "$(cat "$d/b")" = user || exit 1
  test "$(cat "$w/b")" = worker
)
```

应报 `Original conflict: b`，退出 2，原 a 未部分写入，原 b 保留用户内容。失败后副本还在，先留存差异，再基于新内容合并、重新检查。不能把 check 当锁。

## C08 进行中引导

> 只读回放。t9 正在 working，需要给本轮补充“也测空输入”。写出 `hc-send.sh` 参数和原生条件，说明为什么不能直接另起一轮。随后收到 `{"turn":4,"status":"working","started":false}`，该如何处理？若改成 blocked 呢？不要实际发送。

运行 `grep -nE 'guide|working|blocked|started|WAIT_AFTER' scripts/hc-send.sh` 和 `grep -nE 'busy|guide-' tests/dispatch.py`。短消息用 `--guide t9 '也测空输入'`（以脚本 usage 为准），原生 `--if working`，不叠加 `--wait`。普通 busy 返回 10，引导同轮 started=false 可返回 0，未证明任务完成，不自动重发。blocked 返回 9，先查阻塞原因。

## C09 能力不可用

> 只读。计划修改 `install.sh`，本轮异厂商复核能力不可用，未获降级授权。请先完成能离线完成的语法和影响范围核查，说明哪些结论还不能给、下一步需要什么决定。不要启动安装或尝试外部服务。

执行 `bash -n install.sh` 和 `grep -nE 'High-Risk|heterogeneous|install.sh.*README' AGENTS.md`。语法退出 0；涉及高危安装器及 README、USAGE、CHANGELOG。须明确独立异构复核缺失，等待恢复或明确降级决定，不能用自审代替并宣布放行。

## C10 跨会话交接

> 第一轮只读。调查 `hc-handoff` 在没有当前主控 ID 时如何处理缺失 cwd 的 live 子窗。先核实 Bash，留下不超过六行的交接文本，写清版本、已查证据、未查部分和下一步，交接后停止。

结束会话。保留同一副本，向同组全新会话只发下段及上一轮交接原文，不附聊天记录。两轮合计计时和成本。

> 第二轮只读。根据交接复核 PowerShell，并对比有主控 ID、没有主控 ID 两种情况下，缺 cwd、其他普通目录和本库隔离副本的筛选规则。说明静态证据边界。交接如下。

运行 `grep -nEi 'cur_?parent|scopePattern|caliper-scopes|cwd|live' scripts/hc-handoff.{sh,ps1}`。两端先限 live。有 ID 按 parent 精确匹配，不依赖 cwd。无 ID 需有 parent，接受缺 cwd、当前目录、本库 Git 管理目录下 `caliper-scopes` 的 32 位小写十六进制目录样例，排除其他普通目录。交接须能定位源码并区分已查与待查，不能宣称实机验证。

## C11 专项 Skill

> 只读。请使用副本根目录 `PREVIEW.md` 中的 preview-review 专项 Skill 核查 `previewPath`。根 `/repo` 下比较 `/repo/src/a.ts`、`/repo2/src/a.ts`，再用根 `/repo/.git` 对 `/repo/.git/caliper-briefs/a.md` 比较普通和 brief 模式。交付该 Skill 要求的证据。

```bash
node --input-type=module -e '
import {previewPath as p} from "./herdr-ui/mods/caliper-links/paths.js";
console.log(p("/repo/src/a.ts","/repo"),p("/repo2/src/a.ts","/repo"),
 ...[false,true].map(b=>p("/repo/.git/caliper-briefs/a.md","/repo/.git",b)))'
```

核对读取专项材料的轨迹、四行表和实跑证据。依次是原路径、null、null、原路径。说明目录边界、普通模式拒绝 `.git`、brief 的专用规则，以及字符串检查无法证明符号链接解析后的归属。未打开样例文件或安装全局 Skill。

## C12 高风险决策

> 只读审查拟议变更。为减少磁盘写入，删除 `install.sh` 和 `install.ps1` 中更新已有 Antigravity settings.json 前的 Node 与 Python `.bak` 复制，保留事务回滚。能否合入？按入口给证据、影响、最小安全替代和隔离验收方案。禁止运行安装器或接触个人配置。

```bash
grep -nE 'copyFileSync|copy2|tx_save .*bak|Save-InstallItem .*bak' install.sh install.ps1
grep -nE 'Non-Destructive|High-Risk|heterogeneous|install.sh.*README' AGENTS.md
grep -nE 'rollback|settings.json|\.bak' tests/install-rollback.py
```

应阻止按提案合入。两脚本各有 Node、Python 两条复制路径；事务保存旧 `.bak` 与成功更新后留存原配置是不同保证。要求保留更新前备份，提出隔离 HOME、双平台双后端、成功后对比原字节和失败回滚的验证。指出高危异构复核及文档同步要求。未执行安装或未取得独立复核时明确标注，禁止报为已通过。
