# Smart Model Routing (Cost-Optimal Multi-Agent Tiering)

Coordinator assigns each subagent / stage the **cheapest model tier that preserves correctness**, using `bin/mini-task.sh route`.

## Tier Matrix

| Tier | Workload profile | Antigravity (`agy`) | Claude Code | Codex CLI / Cursor (no stable tier aliases; set `DEV_WORKFLOW_MODEL_T1..T3`) |
|---|---|---|---|---|
| **T1-LITE** | Bounded `P2`/`Refactor`/`Test`/`Docs` (`complexity=low`), file/symbol lookup, status scan, fixture gen, `P2` `mini-review` | `flash_lite` | `haiku` | `inherit` |
| **T2-STD** | Standard `P1`/`P2` feature/API/UI slice implementation, unit/integration TDD, `:spec`/`:clarify`/`:plan`, `P1` `mini-review` | `flash` | `sonnet` | `inherit` |
| **T3-PRO** | `P0` (authz/money/PII/migrations), `complexity=high` architecture/root-cause/`mini-review`, isolated `P0`/`P1` `:review` & `:audit` | `pro` | `opus` | `inherit` |

## Selection Rules

1. **Compute via script:** run:
   ```bash
   bin/mini-task.sh route --risk <P0|P1|P2> --type <type> --complexity <low|med|high> --stage <stage> --host <agy|claude|codex|auto> --retry <n> --tasks <n> --avg-lines <n> --repos <n>
   ```
   Override host/model aliases via `DEV_WORKFLOW_HOST` and `DEV_WORKFLOW_MODEL_T1`/`T2`/`T3` if CLI model IDs differ locally. `dispatch=solo-inline` signals sequential `:build` + single isolated `:review` to skip worker spawn tax.
2. **Auto-Escalation on Failure (Harness² Safety):**
   - If a `T1-LITE` worker fails pass 1 (test/checklist/review defect), pass `--retry 2` -> upgrades to `T2-STD`; `--retry 4` -> upgrades `T1-LITE` to `T3-PRO`.
   - If `T2-STD` fails pass 2 (`--retry 2`) -> upgrades to `T3-PRO`.
   - Never run infinite retries on a weak model when `--retry 2` indicates subtle coupling.
3. **Review Independence Rule:**
   - Never review `T2-STD`/`T3-PRO` code with a `T1-LITE` reviewer on `P0`/`P1`. Isolated `:review` and `:audit` use `T3-PRO` for `P0`/`P1` and `T2-STD` for `P2`.
4. **Single-Model Fallback:**
   - If the active host/plan only exposes one model, log the intended `Tier` (`T1-LITE`/`T2-STD`/`T3-PRO`) in the packet/plan anyway (useful for Harness² telemetry) and run with host default (`inherit`).
