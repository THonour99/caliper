# Embedded Project `AGENTS.md` Starter Template (MCU / RTOS / BSP / Safety-Critical Firmware)

Use this optional starter at the repository root. Identify the actual target, build configuration, toolchain and operating environment first. Replace examples with project-specific requirements and remove irrelevant sections.

```markdown
# AGENTS.md — <Embedded Project Name>

## 1. Target Hardware & Objective Gates
- Target MCU / Board / Package: `<e.g., STM32G070CBTx LQFP48 / STM32H743VIT6 LQFP100 / ESP32-S3>`
- Firmware Build (all targets): `<e.g., UV4.exe / cmake --build / idf.py build>` -> 0 Error, no net new warnings
- Host / CI Regression Gates: `<e.g., unittest / ctest / node / clang host tests>` -> all PASS
- Packaging / Static Gates (optional): `<e.g., build_deb / revision check / doxygen check>`
- Hardware Docs Baseline: `<RM / DS / Errata / Schematic paths>`

## 2. Embedded Hard Invariants (≤ 15 items; keep only items applicable to this MCU/product)
1. **Safety-Critical & Fail-Safe**: `<actuator/state-machine interlocks, safe default pin/power states, watchdog paths>`
2. **Bootloader / OTA / Release Boundary**: `<linker scatter/handoff flags, upgrade safety, forbidden local config files in Git>`
3. **Realtime, DMA & Interrupts**: `<no long blocking/critical sections in bus I/O or ISR; IRQ priority bounds; if MCU has DCache/DTCM/MPU, specify section, 32B alignment & clean/invalidate>`
4. **Layering & API Single Source of Truth**: `<e.g., device/ zero HAL; bsp/ zero RTOS; public .h Doxygen is authoritative—do NOT duplicate prototypes into Markdown>`
5. **Manual & Errata First**: `<verify RM/DS/Errata before changing clocks, pin AF, DMA, flags, or recovery state machines>`
6. **Toolchain Compatibility**: `<e.g., ARMCC V5 C99 / GCC / Clang compatibility & golden sample path>`

## 3. High-Risk Paths
- List applicable areas and required independent checks. Specify when host, target or hardware evidence is required.
- Safety-critical state machines, actuator/release triggers, and external command/maintenance gates
- Bootloader handoff, linker scripts (`.sct`/`.ld`), OTA/XMODEM/packaging scripts
- DMA/IRQ/WWDG/clock/pin-mux/startup code, MPU/Cache config, and IDE/build project files (`.uvprojx`/`CMakeLists.txt`)

## 4. Living Docs & Doc Sync Map (Coordinator minimally updates right-hand doc in the SAME round)
- Board/pin/clock/DMA/IRQ/linker changes -> update `<hardware_resource_map.md>` (affected rows only)
- Public `.h` / protocol / state-machine changes -> update `<interface_or_state_doc.md>` (minimal examples only)
- Packaging / deployment / build toolchain changes -> update `<README_packaging.md>` or `AGENTS.md`
- Milestones / HIL bench results / tech-debt compromises -> update `<acceptance_ledger.md>`
- Draft proposals (`待确认`) or old blueprints (`Status: Historical / Frozen`) are not maintained as current truth.

## 5. Collaboration & Git Hygiene
- Relevant project skills: `<path and target applicability>`. Check the current build configuration before applying board or protocol guidance.
- On-board flashing / HIL verification requires explicit user authorization (`embedded-hw-verify`).
- Never modify code, flash hardware, or `git commit/push` without explicit user approval.
- Commit format: `<type>(<scope>): <concise summary>`；stage explicitly (`git add <paths>`), never `git add -A`.
- Excluded from Git: `AGENTS.md`, local build/IDE/packaging secrets, logs, temp outputs.
```

For the [optional Herdr summary](playbooks.md#3-optional-herdr-summary), report host tests, target builds and board verification separately. Keep missing hardware evidence unverified.
