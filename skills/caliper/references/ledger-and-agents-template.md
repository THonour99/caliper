# Project `AGENTS.md` & Traceability Templates

## 1. Compact Universal Project `AGENTS.md` Starter (~20-30 lines)

Place at a new repository's root. Keep generic multi-model orchestration in global `caliper`, and put **only project-specific rules** here (cap core invariants at ≤ 15 items). For MCU/RTOS/BSP embedded projects, use [embedded-agents-template.md](embedded-agents-template.md) instead.

```markdown
# AGENTS.md — <Project Name>

## 1. Hard Invariants (Project-Specific, ≤ 15 items)
- <e.g., Layering / API compatibility / concurrency / memory / security rules>
- <e.g., Golden sample path for style & test conventions>

## 2. Objective Verification Gates (Must run & report raw results)
- Build: `<exact build command>`
- Tests: `<exact unit/integration test command>`
- Static/Lint (optional): `<exact lint or gate command>`

## 3. High-Risk Paths (Trigger High-Risk Tier: `high` implementation + heterogeneous clean-room review)
- `<e.g., src/auth/, db/migrations/, core/concurrency/>`

## 4. Doc Sync Map (Code path touched -> Coordinator minimally updates right-hand doc before sign-off)
- `<e.g., src/api/, schema/>` -> `<docs/architecture.md>`
- `<e.g., Dockerfile, .env.example>` -> `<README.md>`
- Historical/design proposals marked `Frozen` are read-only background, never maintained.

## 5. Collaboration & Local Overrides
- In Herdr (`$HC_TERMINAL_ID` set), for multi-file features, refactors, tricky bug debugging, perf optimizations, architecture design, or code reviews, read and follow `~/.agents/skills/caliper/SKILL.md` first (skip for trivial 1-2 line edits, routine builds, and read-only Q&A).
- Local overrides (if any): `<optional project-only deviation from global defaults>`
- Never modify code or `git commit/push` without explicit user approval.

## 6. Git Hygiene
- Commit format: `<type>(<scope>): <concise summary>`
- Stage explicitly (`git add <paths>`); never `git add -A` / `git add .`.
- Excluded from Git: `<e.g., AGENTS.md, local IDE/session files, private docs>`
```

---

## 2. Optional Milestone Ledger & Tech-Debt Register

Use in a project status doc when running multi-phase projects:

```markdown
## Milestone Ledger

| Milestone / Task | Status | Date | Commit | Build Gate | Test Gate | Notes |
|---|---|---|---|---|---|---|
| `<ID & Name>` | Done / Pending | YYYY-MM-DD | `<sha>` | `PASS / 0E` | `N/N PASS` | `<key metrics>` |

## Deviation & Tech-Debt Register

| ID | Logged In | Compromise Description | Reason | Affected Files | Mandatory Close-Out | Status |
|---|---|---|---|---|---|---|
| `TD-01` | `<Task>` | `<Temporary shortcut>` | `<Why>` | `<files>` | `<Target milestone>` | Open / Closed |
```

---

## 3. Optional `caliper-herdr-ui` Live Contract & Custom Pipeline

When [caliper-herdr-ui](https://github.com/kovarit/caliper-herdr-ui) is installed:
- **Per-project pipeline** (`.caliper/pipeline.json`): optionally generated alongside `AGENTS.md` during onboarding; overrides the default 5 stages in Herdr's top Vernier Bar automatically when switching Spaces.
- **Live task contract** (`<git-dir>/caliper-run.json`, never pollutes Git): Coordinator may write current task state so the Mission Caliper cockpit displays live goal, whitelist chips, and P0/P1 counters:

```json
{
  "goal": "Implement timeout retry for module A",
  "playbook": "0->1 Feature",
  "stage": "impl",
  "p0": 0,
  "p1": 1,
  "whitelist": ["src/module_a.c", "tests/test_module_a.c"],
  "metric": { "name": "Latency", "value": "12ms -> 4ms" }
}
```
