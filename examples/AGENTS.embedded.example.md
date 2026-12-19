# AGENTS.md — `sensor-node-fw`（嵌入式固件示例）

> 本文件为脱敏示例，展示如何在 STM32 / FreeRTOS 固件仓库中对接全局 `caliper`。

## 1. 目标硬件与客观验收门禁（按改动范围运行对应门禁，交付前跑全部适用构建与测试门禁）
- **目标 MCU / RTOS**：`STM32G474RE`（LQFP64, Cortex-M4），FreeRTOS 10.5。
- **固件构建**：`cmake --build build/debug && cmake --build build/release`（均须 **0 Error**，不净增 Warning，记录 Flash/RAM 占用）。
- **主机单元测试**：`ctest --test-dir build/host-test --output-on-failure`（全部 PASS）。
- **静态门禁**：`python3 scripts/check_headers.py`（检查跨层 `#include` 与公共 `.h` Doxygen 完整度）。

## 2. 嵌入式硬红线（≤ 15 条）
1. **严格分层**：`device/` 禁含芯片 HAL 头；`bsp/` 禁含 FreeRTOS 头；`driver/` 仅调用 `device/` 接口。
2. **实时性与中断安全**：总线 I/O 与错误恢复禁长临界区关中断；调用 `FromISR` 的中断抢占优先级须在 `5..15`。
3. **DMA 与安全默认电平**：DMA 缓冲禁止落任务栈，长度按硬件对齐要求配置；执行器输出引脚复位默认安全低电平。
4. **头文件即唯一真相**：公共 `.h` 须含 `@brief/@param/@retval` Doxygen 注释，禁止在 Markdown 中重复抄写全量函数原型。
5. **手册与勘误先行**：改时钟、引脚 AF、DMA、标志清除或状态机恢复前，须先查官方 RM/DS/Errata 并在注释注明章节号。

## 3. 高风险路径与证据

对以下改动安排独立只读复核。复用本项目的构建和板级验证指引，分别记录主机测试、目标编译链接、板上结果。未经授权不操作设备。
- `firmware/bsp/dma/`、`firmware/bsp/clock/`、`firmware/startup/`、`linker/*.ld`
- `firmware/app/safety_fsm.c`（安全关键状态机与看门狗联锁）
- `CMakeLists.txt`、`bootloader/`（构建配置与固件升级交接）

## 4. 活文档与同步映射（交付前核对 `git diff --name-only` 同轮最小增量同步）
- `firmware/board/**`、引脚/时钟/DMA/IRQ/链接脚本变更 → 更新 `docs/hardware_resource_map.md` 对应行
- `firmware/**/interface/*.h` 公开签名或初始化宏变更 → 更新 `docs/developer_guide.md` 最小调用示例
- 里程碑完成、台架/实机验证或引入临时偏差 → 更新 `docs/acceptance_ledger.md`
- 顶部标明 `Status: Historical / Frozen` 的早期评审文档只作背景参考，不再维护

## 5. 协作与 Git 卫生
- 明确的开发/修复请求在授权范围内直接完成修改并跑对应主机/编译验证；只读/分析请求严禁改文件。
- 刷写实机、板上 HIL 操作、扩大范围修改及 `git commit/push` 须先获用户明确确认。
- 提交格式：`<type>(<scope>): <简明中文单行摘要>`；显式按路径 `git add <paths>`，禁 `git add -A`。
- 排除入库：`AGENTS.md`、`build/`、本地调试配置与临时日志。
