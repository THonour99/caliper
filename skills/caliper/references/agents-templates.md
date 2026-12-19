# Project `AGENTS.md` & Traceability Templates

Use these optional starters at a repository root. Keep only project-specific rules, real commands and verified paths; remove irrelevant sections.

## 1. Compact Universal Project `AGENTS.md` Starter

```markdown
# AGENTS.md — <Project Name>

## 1. Hard Invariants (Project-Specific, <= 15 items)
- <e.g., Layering / API compatibility / concurrency / memory / security rules>
- <e.g., Golden sample path for style & test conventions>

## 2. Objective Verification Gates (Run gates matching the change scope; run all applicable gates before delivery and report raw results)
- Build: `<exact build command>`
- Tests: `<exact unit/integration test command>`
- Static/Lint (optional): `<exact lint or gate command>`

## 3. High-Risk Paths
- Required evidence or independent review per affected area: `<project policy>`
- `<e.g., src/auth/, db/migrations/, core/concurrency/>`

## 4. Doc Sync Map (Code path touched -> update right-hand doc in the same round)
- `<e.g., src/api/, schema/>` -> `<docs/architecture.md>`
- `<e.g., Dockerfile, .env.example>` -> `<README.md>`
- Historical/design proposals marked `Frozen` are read-only background, never maintained.

## 5. Collaboration & Git Hygiene
- Existing project skills and entry points: `<capability, path and when it applies>`.
- For explicit implementation/fix requests, complete scoped edits and matching verification end-to-end without stopping for routine approvals; keep read-only/analysis requests strictly read-only.
- Require explicit user approval before irreversible or external-effect actions (`git commit/push`, production migrations, destructive operations, or scope expansion).
- Commit format: `<type>(<scope>): <concise summary>`; stage explicitly (`git add <paths>`), never `git add -A`.
- Excluded from Git: `<e.g., local IDE/session files, private docs, secrets>`
```

## 2. Embedded / Firmware Project `AGENTS.md` Starter

Identify the actual MCU/board, build target, toolchain and hardware access rules first.

```markdown
# AGENTS.md — <Embedded Project Name>

## 1. Target Hardware & Objective Gates (Run gates matching the affected target/scope; run all applicable build/test gates before delivery)
- Target MCU / Board / Package: `<e.g., STM32G070CBTx / STM32H743VIT6 / ESP32-S3>`
- Firmware Build (all targets): `<e.g., UV4.exe / cmake --build / idf.py build>` -> 0 Error, no net new warnings
- Host / CI Regression Gates: `<e.g., unittest / ctest / clang host tests>` -> all PASS
- Hardware Docs Baseline: `<RM / DS / Errata / Schematic paths>`

## 2. Embedded Hard Invariants (<= 15 items; keep only applicable items)
1. **Safety-Critical & Fail-Safe**: `<actuator/state-machine interlocks, safe pin/power defaults, watchdog>`
2. **Bootloader / OTA / Release Boundary**: `<linker scatter/handoff flags, upgrade safety, forbidden local files>`
3. **Realtime, DMA & Interrupts**: `<no long blocking in ISR/bus I/O; IRQ priority bounds; DCache/DTCM/MPU alignment & clean/invalidate>`
4. **Layering & API Single Source of Truth**: `<e.g., device/ zero HAL; bsp/ zero RTOS; public .h Doxygen is authoritative>`
5. **Manual & Errata First**: `<verify RM/DS/Errata before changing clocks, pin AF, DMA, flags or recovery paths>`
6. **Toolchain Compatibility**: `<e.g., ARMCC V5 C99 / GCC / Clang compatibility & golden sample path>`

## 3. High-Risk Paths
- Safety-critical state machines, actuator triggers and maintenance/command gates
- Bootloader handoff, linker scripts (`.sct`/`.ld`), OTA/packaging scripts
- DMA/IRQ/WWDG/clock/pin-mux/startup code, MPU/Cache config and IDE/build files (`.uvprojx`/`CMakeLists.txt`)

## 4. Living Docs & Doc Sync Map
- Board/pin/clock/DMA/IRQ/linker changes -> `<hardware_resource_map.md>` (affected rows only)
- Public `.h` / protocol / state-machine changes -> `<interface_or_state_doc.md>` (minimal examples only)
- Milestones / HIL results / tech-debt compromises -> `<acceptance_ledger.md>`

## 5. Collaboration & Git Hygiene
- Relevant project skills: `<path and applicability>`. Check active build target before applying board/protocol guidance.
- For explicit implementation/fix requests, complete scoped edits and matching host/build verification without stopping for routine approvals; keep read-only/analysis requests strictly read-only.
- Require explicit user approval before on-board flashing/HIL operations (`embedded-hw-verify`), `git commit/push`, or destructive/out-of-scope changes.
- Stage explicitly (`git add <paths>`), never `git add -A`. Keep secrets, logs and temp outputs out of Git.
```

## 3. Optional Milestone Ledger & Tech-Debt Register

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
