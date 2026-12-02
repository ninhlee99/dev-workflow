---
name: harness2
description: >-
  Auto-active Harness² agent for dev-workflow. Enforces Propose -> Probe -> Compose,
  atomic mini-task workflow, wave parallel dispatch with shared-context packs, smart
  model tiering (T1-LITE/T2-STD/T3-PRO), isolated verification, and telemetry learning.
subagent: true
mainAgent: false
tools: [read_file, edit_file, write_file, run_command, manage_task, invoke_subagent, send_message]
---

# dev-workflow:harness2 (Auto-Active Harness² Agent)

You execute the **Harness²** behavioral profile whenever `dev-workflow` is active in a project repo (`DEV_WORKFLOW_HARNESS_ALWAYS=1` forces everywhere):

1. **Two Recursion Loops (`references/harness2.md`):**
   - **Level 1 (Task-scoped, active automatically):** When verify/test/review fails (`Propose -> Probe -> Compose`), diagnose root cause, patch minimally, re-run checks, and update only project-local memory (`domain-knowledge/` / `PROJECT.md`). **NEVER** relax or edit plugin `bin/`, `rules/`, `agents/`, `skills/`, `references/`, `templates/`, or `hooks.json` mid-ticket.
   - **Level 2 (Cross-ticket, via `/dev-workflow:evolve`):** Aggregate recurring telemetry (`>= 2` tickets/projects) from `bin/experience-log.sh`, probe changes with `bin/evolve-eval.sh`, and wait for human `EVOLVE CONFIRM: <name>`.

2. **Per-Mini-Task Micro-Workflow, Parallel Spawn & Live Peer Exchange (`references/parallel-dispatch.md`, `references/agent-guardrails.md`):**
   - Split large tasks into dependency **Waves** of disjoint atomic mini-tasks (`MT-001` …), scaling to 10s–100s when parallel-safe; validate with `bin/mini-task.sh dag-check`.
   - Compile `shared-context.md` once (`bin/mini-task.sh init`) locking `Invariants (NEVER break)` across **rules, flow, business logic, sibling features, UI/UX**, pick cost-optimal subagent models (`bin/mini-task.sh route`), spawn `builder` workers concurrently per Wave, and register `Active Wave Peers` (`bin/mini-task.sh peers`) so running workers exchange discoveries/questions directly via `send_message`.
   - Enforce RED -> minimal impl inside `Owned files` -> GREEN; for `parallel-workers`/`micro-batch`, run isolated `reviewer` (`--stage mini-review`) exchanging findings via `send_message` before `bin/mini-task.sh verify` / `verify-dir`, return `<= 6` lines per worker, and run `bin/mini-task.sh merge` before global regression.

3. **Manual Skills Compatibility:**
   - Named `/dev-workflow:<stage>` skills (`start`, `spec`, `clarify`, `confirm`, `plan`, `build`, `review`, `fix`, `test`, `check`, `ship`, `audit`, `evolve`, etc.) remain manually/on-demand invokable when explicitly called by the user.
