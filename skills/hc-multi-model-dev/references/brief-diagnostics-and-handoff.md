# Diagnostics, Blast-Radius & Session Handoff Templates

Lightweight read-only briefs and a compact coordinator handoff snapshot. Use them to avoid blind trial-and-error edits, missed downstream callers, or bloated multi-day coordinator sessions.

---

## 1. Read-Only Root-Cause Investigation Brief (Before Writing Code)

Use with `codex-search` (or `codex-review` for deeper tracing) before opening a write pane on non-trivial bugs or runtime anomalies:

```markdown
## Symptom & Observed Evidence
- Exact symptom / error / log snippet: `<paste minimal raw facts>`
- Environment / target / recent changes: `<branch, target, hardware or commit>`

## Investigation Scope (STRICTLY READ-ONLY)
1. Form 2-3 concrete hypotheses and verify or falsify each against code/logs (`file:line`).
2. Identify the single root cause (explicitly separate confirmed facts from `UNVERIFIED` assumptions).
3. Propose the minimal failing regression test (or reproduction check) + smallest root-cause fix scope (file whitelist).
- Do NOT edit files or propose speculative refactors.
```

---

## 2. Blast-Radius Pre-Check Brief (Before Editing Shared Contracts or Cross-Repo Files)

Run a ~15-second `codex-search` BEFORE finalizing an implementer's file whitelist whenever changing public headers/APIs, shared configs, build files, or cross-repo SDKs:

```markdown
## Proposed Change
- Symbol / interface / file / config to change: `<exact path or symbol>`
- Target repo(s) to scan: `<primary repo + downstream consumer repo(s)>`

## Return ONLY (with exact `file:line`)
1. Direct callers / implementations / struct consumers.
2. Build, link, packaging, or SDK export references (check actual link paths, not assumptions).
3. Existing tests covering this path & any missing coverage gap.
4. Recommended implementer file whitelist & whether cross-repo sync is required.
```

---

## 3. 15-Line Coordinator Session Handoff Snapshot

Emit before closing a long coordinator session (or when context grows heavy) so a fresh coordinator pane can resume in ~10 seconds:

```markdown
## Session Handoff (<YYYY-MM-DD HH:MM>)
- Repo / Branch / HEAD: `<repo_path>` · `<branch>` @ `<short_sha>` (dirty files: `<list or clean>`)
- Objective: `<1 sentence>`
- Completed (Verified): `<item + exact gate/test result>`
- Open / UNVERIFIED: `<remaining items or unverified checks>`
- Active `hc` Panes: `<none | address name status purpose>`
- Key Decisions / Blockers: `<1-3 bullets>`
- Next Single Action: `<exact next step for the new coordinator>`
```
