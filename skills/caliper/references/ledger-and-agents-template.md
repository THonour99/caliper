# Project `AGENTS.md` & Traceability Templates

## 1. Compact Universal Project `AGENTS.md` Starter (~20-30 lines)

Use this optional starter at the repository root. Keep only project-specific rules and relevant examples. Firmware teams can start with the [embedded template](embedded-agents-template.md).

```markdown
# AGENTS.md — <Project Name>

## 1. Hard Invariants (Project-Specific, ≤ 15 items)
- <e.g., Layering / API compatibility / concurrency / memory / security rules>
- <e.g., Golden sample path for style & test conventions>

## 2. Objective Verification Gates (Must run & report raw results)
- Build: `<exact build command>`
- Tests: `<exact unit/integration test command>`
- Static/Lint (optional): `<exact lint or gate command>`

## 3. High-Risk Paths
- Required evidence or independent review per affected area and how to run it: `<project policy>`
- `<e.g., src/auth/, db/migrations/, core/concurrency/>`

## 4. Doc Sync Map (Code path touched -> Coordinator minimally updates right-hand doc before sign-off)
- `<e.g., src/api/, schema/>` -> `<docs/architecture.md>`
- `<e.g., Dockerfile, .env.example>` -> `<README.md>`
- Historical/design proposals marked `Frozen` are read-only background, never maintained.

## 5. Collaboration & Local Overrides
- Existing project skills and their entry points: `<capability, path and when it applies>`. Use the installed Caliper guide for coordination in Herdr when available.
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

## 3. Optional Herdr summary

See [the coordinator reporting instructions](playbooks.md#3-optional-herdr-summary). Keep the acceptance ledger independent of the short-lived UI report. The summary needs no project configuration.
