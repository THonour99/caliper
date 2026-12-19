# AGENTS.md — `order-service`（Web / 后端项目示例）

> 本文件为脱敏示例，展示如何在 TypeScript / Node 或 Python 服务端仓库中对接全局 `caliper`。

## 1. 技术栈与客观验收门禁（按改动范围运行对应门禁，交付前跑全部适用门禁）
- **运行栈**：Node.js 22 + TypeScript + PostgreSQL（Prisma）。
- **类型与构建**：`pnpm typecheck && pnpm build`（0 Error）。
- **测试门禁**：`pnpm test`（单元 + 集成测试全绿；数据库迁移变更需额外跑 `pnpm test:migration`）。
- **代码规范**：`pnpm lint`（0 Error，不净增 Warning）。

## 2. 项目硬红线（≤ 15 条）
1. **契约先行**：对外 REST/GraphQL Schema 与 DTO 变更须先冻结接口定义，严禁破坏已发布 v1 字段兼容性。
2. **事务与幂等**：所有涉及资金、库存或跨表状态流转的写操作必须包在显式数据库事务中，且带幂等键校验。
3. **鉴权与数据隔离**：禁止在业务层绕过统一认证/权限中间件；所有租户查询必须显式带 `tenantId` 过滤。
4. **禁止硬编码密钥**：任何 API Key、数据库连接串、JWT Secret 仅允许从环境变量读取，严禁写入代码或示例配置。
5. **范围守卫**：未经明确授权不改数据库历史 migration 文件，不顺手重构白名单外的业务模块。

## 3. 高风险路径与证据

对以下改动安排独立只读复核。按影响范围验证跨租户访问、旧数据迁移或订单重复提交。迁移测试使用隔离数据库。
- `src/auth/**`、`src/middleware/rbac.ts`（认证、鉴权与会话）
- `prisma/schema.prisma`、`prisma/migrations/**`（数据模型与迁移）
- `src/billing/**`、`src/orders/state-machine.ts`（交易状态机、并发锁与幂等）

## 4. 活文档与同步映射（交付前核对 `git diff --name-only` 同轮最小增量同步）
- `src/api/**`、`openapi.yaml` 变更 → 更新 `docs/api-overview.md` 对应接口摘要
- `prisma/schema.prisma` 变更 → 更新 `docs/data-model.md` 核心实体关系表
- `.env.example`、`Dockerfile`、`docker-compose.yml` 变更 → 更新 `README.md` 本地启动与环境变量说明
- 顶部标明 `Status: Historical / Frozen` 的 RFC/方案评审稿不再维护

## 5. 协作与 Git 卫生
- 明确的开发/修复请求在授权范围内直接完成修改并跑对应验证；只读/分析请求严禁改文件。
- 生产迁移、破坏性操作、扩大范围修改及 `git commit/push` 须先获用户明确确认。
- 提交格式：`<type>(<scope>): <简明摘要>`；显式按路径 `git add <paths>`，禁 `git add -A`。
- 排除入库：`AGENTS.md`、`.env`、`.env.local`、本地覆盖日志与构建产物。
