# Choosing help and machines

Start with the cheapest way to obtain the missing result. A direct change can include several files and tests. A one-line change to a public default may need an independent review. Estimate the benefit of another perspective against briefing time, context and coordination. No score or fixed team is required.

| Missing result | Responsibility | Typical Herdr template |
|---|---|---|
| An unknown fact or affected caller | Researcher traces evidence | `codex-search` |
| A costly interface decision | Architect compares tradeoffs | `codex-arch` |
| A separable implementation | Engineer owns the change and focused checks | `codex-impl`, `codex-impl-high` |
| A fresh assessment of risk | Reviewer inspects the candidate read-only | `codex-review` or the profile's review template |
| Evidence from an actual build or user path | Verifier checks acceptance in the authorized environment | `codex-verify` |

## Choosing the execution surface

- **Lead's own tools**: best for familiar, self-contained edits and quick lookups.
- **Host subagent**: good for a bounded read-only question inside the same model family and machine.
- **Herdr pane (`hc run --bg`)**: choose for a distinct provider/model, strict read-only/plan sandbox, interactive steering, long-running work or another machine.
- **Remote machine (`--on <machine>`)**: check `hc machine ls`. When work needs another OS, toolchain, GPU or attached hardware, run there directly (`hc run --bg --on <box> --cwd <dir> ...`, `hc exec --on <box>`, `hc file read|edit --on <box>`, `hc put <box/t> <file>`). Never assume local paths exist on a remote host.

## Independence and fallbacks

- One person or model can cover several responsibilities unless independence is required. Check actual tools, subscriptions, access and `hc templates` before relying on a role. Respect user preferences and project requirements over profile defaults.
- A separate session with the same model provides a fresh context. A cross-provider check requires a different provider to actually inspect the candidate.
- If an optional specialist is unavailable, reuse another suitable capability or finish locally. If a required independent check is unavailable, complete other work and report the gap explicitly. Never relabel self-review as independent.
- For example, let a researcher check a data format while the lead traces consumers. Once the format is settled, one writer can implement it while another builds an independent consumer fixture. If both must edit the same parser, keep one writer and give the other a narrower read-only question.
