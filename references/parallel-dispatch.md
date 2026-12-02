# Parallel Mini-Task Dispatch & Token-Sharing Protocol

Every task — small or split across 10s–100s of parallel workers — enforces the full micro-workflow with **zero shared-knowledge waste**.

## 1. Atomic Mini-Task Workflow (Mandatory Per Unit)

Every leaf mini-task (`MT-001` … `MT-NNN`) MUST complete its own closed loop:

1. **Read Shared Context & Guardrails Only:** read `worklogs/<Ticket>/shared-context.md` (`Invariants` + `Frozen contracts` + exact `Owned files`), applying `references/agent-guardrails.md`. Never grep the whole repo or mutate files outside `Owned files`.
2. **TDD RED (4 Test Axes Mandatory):** write/update failing tests covering **Valid**, **Invalid/Error**, **Boundary/Edge**, and **Security** cases (`injection`, `authz`, bounds, leaks), run `RED command`, confirm failure proves missing behavior.
3. **Minimal Impl (Zero Drift):** implement strictly inside `Owned files` preserving flow, state, logic, sibling features, and UI/UX tokens/states. If a contract conflicts, STOP and escalate upstream.
4. **TDD GREEN + Security + Local Hygiene:** run `GREEN command` + impacted regression/lint/typecheck, verify security checks + zero unhandled crashes (`Exit = 0`).
5. **Write Atomic Packet (`mini-tasks/<MT-ID>.md`):** builder fills `templates/mini-task-packet.md` including `Invariants preserved:`, `Test matrix:` (`valid/invalid/edge/security`), `Security check:`, and RED/GREEN evidence.
6. **Mandatory Independent Peer Review (Before Coordinator Handoff):**
   - Spawn an **isolated Reviewer subagent** (NEVER the builder agent, NEVER given builder's chat reasoning) at tier `bin/mini-task.sh route --stage mini-review --risk <P0|P1|P2> --complexity <low|med|high>`.
   - Pass ONLY: `MT-ID` AC row, `shared-context.md` (`Invariants` + `Frozen contracts`), `git diff -- <Owned files>`, and `mini-tasks/<MT-ID>.md` (`RED`/`GREEN`).
   - Reviewer hunts real bugs (`500`/nil, `missing` edge/AC, `injection`, `case`, fake/tautological test assertions) **AND** verifies the **5 Pillars** in `references/agent-guardrails.md` (rules/scope, flow/state, business logic, sibling features, UI/UX fidelity).
   - If Reviewer finds any `P0`/`P1` bug: return to Builder to fix + re-run RED/GREEN + re-review (max 2 passes, auto-escalate tier with `--retry 2`; escalate to Coordinator if still failing).
   - Reviewer fills `Reviewer agent`, `Reviewer tier`, `Reviewed diff`, `Review findings`, `Review verdict: PASS`, checks the peer-review box, and ONLY THEN passes `bin/mini-task.sh verify <packet>`.
7. **Compact Handoff to Coordinator:** return **<= 6 lines** (`PASS | MT-ID | Builder+Reviewer Tier | Owned files | packet path | 1-line discovery`). Holds for BOTH single delegated tasks and parallel 10s–100s mini-tasks.

## 2. Execution Mode Threshold & Large-Task Fan-Out

Avoid subagent spawn overhead (`~3k–8k` tokens per worker) on small/medium single-repo changes:

- **`solo-inline` (`1–4` tasks, `<= 45` avg lines, `complexity != high`, `Risk != P0`, single repo):** implement sequential TDD slices directly in `:build` (`05-impl-log.md`) and run one isolated `:review` (G7) — do **not** spawn per-task workers or per-task `mini-review` agents.
- **`micro-batch` (`2–4` low-complexity edits `<= 15` lines sharing one runner):** batch into 1 worker.
- **`parallel-workers` (`>= 5` independent tasks, `complexity == high` multi-unit, `P0` multi-unit, or `>= 2` services/repos):** shard into **Waves** with disjoint ownership (`Owned files`), `bin/mini-task.sh dag-check`, `shared-context.md`, and mandatory per-task `mini-review`.

When using `parallel-workers` (up to 10s–100s of units):

- **Concurrency cap (3–5 builders at once):** a larger wave runs in batches of 3–5, so a wrong contract surfaces before it is repeated across many workers.
- **Partition into Waves:** group independent tasks with no mutual dependency into `Wave 1`, `Wave 2`, …
- **Disjoint File Ownership (Mandatory within a Wave):** two workers in the same wave MUST NOT edit the same file (`Owned files` disjoint; enforced by `bin/mini-task.sh verify-dir`).
- **Contract Freeze Before Wave 1:** API payloads, schemas, types, and shared helper signatures are frozen into `shared-context.md` before spawning Wave 1 workers.
- **Retire bloated agents:** reuse a builder or reviewer for follow-up rounds while its context is small; past roughly 100k tokens (or when the host reports it nearly full), spawn a fresh one with a short brief: task, `Owned files`, open findings, packet path. Re-register its ID with `mini-task.sh peers`. A fresh reviewer stays isolated from builder reasoning.
- **Live Peer Exchange (`send_message` / `/swarm`):**
  1. Coordinator spawns all Wave `k` `builder` subagents concurrently (`invoke_subagent` / `Agent`), registers their IDs in `shared-context.md` via `bin/mini-task.sh peers <Ticket> --wave <k> --entry "<MT-ID>|<agent-id>|builder|<owned-files>"`, and passes peer IDs when launching or via `send_message`.
  2. **Builder ↔ Sibling Builder:** if a running worker discovers a shared helper, contract edge, or boundary question, it messages the affected peer + Coordinator directly (`<= 5` lines: `[MT-ID -> target] <fact/question>`) instead of waiting for Wave end or guessing.
  3. **Builder ↔ Reviewer Ping-Pong:** Coordinator spawns `reviewer` (`agents/reviewer.md`, read-only + test runner) and links `builder <-> reviewer` IDs. Reviewer sends `P0`/`P1`/invariant findings directly to Builder via `send_message`; Builder fixes inside `Owned files` and replies directly for re-verification (max 2 passes before `--retry 2` escalation to Coordinator) — avoiding subagent respawn overhead.
- **Worktree / Sandbox Isolation:**
  - If workers run in the same working copy with disjoint `Owned files`, shared builds/lockfiles stay conflict-free; otherwise give parallel authors isolated workspaces (`agy` `Workspace: share|branch`, `claude` `isolation: worktree`, or git worktrees) and merge sequentially per wave.

## 3. Maximum Token-Saving Shared Memory

Multi-agent runs burn tokens primarily through **repeated discovery**, **skill bloat**, and **verbose replies**. Prevent all three:

1. **Compile-Once, Reference-Many (`shared-context.md`):**
   - Run `bin/mini-task.sh init <Ticket>` once.
   - Coordinator does ONE codebase survey and writes frozen interfaces, exact `file:line-range` targets, verified test commands, and reused helpers into `shared-context.md` (keep <= 120 lines).
   - Workers receive **only** a micro-brief (`MT-ID`, `Owned files`, `AC`, `test cmd`, `shared-context.md` pointer) — **do not** load unrelated `SKILL.md` files inside workers.
2. **Cross-Wave Shared Blackboard:**
   - Each worker logs reusable non-obvious discoveries (e.g., `"helper foo() already handles retry at src/net.ts:40-62"`) in `Shared discovery:`.
   - `bin/mini-task.sh merge` deduplicates discoveries into `shared-context.md` (`## Shared blackboard`), so subsequent waves reuse them immediately.
3. **Disk-First Evidence, Ultra-Terse Chat Return:**
   - Full RED/GREEN logs and checklists stay in `mini-tasks/MT-xxx.md` (never pasted verbatim into Coordinator chat).
   - Coordinator context grows by ~40 tokens per worker instead of ~2,000 tokens.
4. **Cost-Aware Micro-Batching Threshold:**
   - Spawning a fresh subagent costs ~3k–8k system-prompt tokens.
   - If adjacent low-complexity edits are `<= 15` lines each on the same test runner (`bin/mini-task.sh route --tasks N --avg-lines L --complexity low` reports `dispatch=micro-batch`), batch 2–4 tiny items into 1 worker instead of spawning separate agents per 3-line edit (each item still gets its own packet or sub-checklist row).

## 4. Coordinator Aggregation & Global Verification

After every wave completes:
1. Run `bin/mini-task.sh verify-dir <worklog>/mini-tasks` (fails if any packet fails, has unchecked box, or overlaps `Owned files` in the same wave).
2. Advance `Shared blackboard` to Wave `k+1`.
3. Once all waves pass, run `bin/mini-task.sh merge <Ticket> [--project <slug>] [--sha <git-sha>]` to aggregate all verified slices and coverage rows into `05-impl-log.md`.
4. Run full integrated regression suite + static checks (`:test`), then isolated `:review` (fresh context, high-tier model for P0/P1) and `:audit` before closing G9.
