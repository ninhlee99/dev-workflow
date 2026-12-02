# dev-workflow rules

1. **Auto-locale:** On first `/dev-workflow:*` command in a workspace, detect language from `DEV_WORKFLOW_LANG`, `LANG`, or user message, store in `domain-knowledge/INDEX.md` (`Chat locale`), and show a one-line switch hint instead of blocking a turn to ask. Keep gate keywords (`CONFIRM G3:`, `AUDIT CONFIRM:`, `PASS`/`FAIL`) in English.
2. **Entry routing:**
   - Epic (>1 repo, mixed `Type`, >4 claims, or multi-part deliverable) -> `/dev-workflow:decompose`.
   - Single ticket -> `/dev-workflow:start` (default) or named `/dev-workflow:<stage>`.
   - Empty/stale domain knowledge -> `/dev-workflow:learning` or `/dev-workflow:coaching`.
3. **Evidence truth:** Never invent `PASS`, `CONFIRM G3:`, `AUDIT CONFIRM:`, SHA, or test output. Run `bin/check-gates.sh` for structural truth; use `bin/check-workspace.sh` for layout health.
4. **Independent verification:** Run `:review` and `:audit` in an isolated subagent / fresh context whenever the host supports subagents (pass only spec, clarify report, ship plan, and `git diff`, never build reasoning).
5. **Engineering floor:** Before claiming G6/G8 `PASS`, verify diff hygiene (`git diff --stat`), static checks (`typecheck`/`lint`/`build` when present), impacted/full regression suite, and clean tracked git status under `--strict`.
6. **Auto-active Harness² agent (`agents/harness2.md`):** Active automatically where plugin rules/hooks load (`hosts/antigravity` `SessionStart`/`PreToolUse`/`Stop`, Claude `agents/`), only in repos of a dev-workflow project (PROJECT.md Repos table, `.dev-workflow.json`, or a workspaces root; `DEV_WORKFLOW_HARNESS_ALWAYS=1` forces it); runs Level-1 `Propose → Probe → Compose` project-only mid-ticket (`DEV_WORKFLOW_TELEMETRY=1`, never weakens plugin gates). Manual `/dev-workflow:<stage>` skills run on demand; use `/dev-workflow:evolve` + `bin/evolve-eval.sh` + `EVOLVE CONFIRM:` for universal edits.
7. **Parallel mini-tasks, anti-drift, 4-axis tests & peer review:** Partition large tasks into Waves of disjoint mini-tasks (`references/parallel-dispatch.md`); lock 5-pillar invariants (`rules/flow/logic/features/UI-UX`) in `shared-context.md` (`references/agent-guardrails.md`), require Valid/Invalid/Edge/Security test cases + isolated peer review (`--stage mini-review`) + `bin/mini-task.sh verify` before handoff, and pick cost-optimal models via `bin/mini-task.sh route`.
