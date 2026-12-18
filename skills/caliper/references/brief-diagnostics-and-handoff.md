# Investigation and handoff

## Read-only diagnosis

```markdown
Trace <observed symptom> on <target, revision, configuration>. Evidence available is <minimal reproduction or log excerpt>. Identify the first divergence and competing explanations. Return confirmed facts with file and line, uncertainties and the smallest check that would distinguish the causes. No edits or execution with side effects.
```

## Impact analysis

```markdown
Changing <shared behavior> affects <known consumer>. Look for other enabled callers, build or packaging selection and downstream data readers within <authorized repositories>. Report the key compatibility assumption, evidence, tests and any uninspected consumers.
```

## Change of lead

Pass this in chat or use the installed `hc-handoff.sh` / `hc-handoff.ps1` when a file is authorized. Supply `--objective`, `--completed`, `--open`, `--decisions` and `--next` (PowerShell `-Objective`, `-Completed`, `-OpenItems`, `-Decisions`, `-NextAction`). Check the chosen coordinator before opening a tab.

```markdown
- Current outcome and latest user change
- Checkout, revision, dirty files and pre-existing work to preserve
- Verified result with command, target and outcome
- Remaining questions, blockers and unverified requirements
- Active panes, ownership and inputs pending
- Decisions and constraints still in force
- Next action and evidence that would complete it
```

The helper lists at most 15 Git status entries. Recheck actual files and live owners at resume. Refresh evidence affected by later changes.
