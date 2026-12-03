---
name: build
description: >-
  TDD then implement. Uses plan/spec/clarify decisions when they exist; self-analyzes
  the ticket directly when they don't. Use /dev-workflow:build standalone or after plan.
argument-hint: "[Ticket ID] Uses confirmed plan if present, else self-analyzes and calls :plan first — implement with TDD and log claim↔test mapping in the worklog. Ticket ID optional, derived if omitted"
arguments: [ticket_id]
disable-model-invocation: false
---

# /dev-workflow:build

Apply `references/skill-quality.md`; this stage owns scoped RED→GREEN evidence at the smallest responsible seam.

## Precondition (check before writing a single line of production code)

A Senior dev handed a ticket checks the spec is confirmed before opening an editor — do the same
here, but "checks" doesn't mean "refuses to start without one already on file":

0. Apply `references/locale.md` (auto-detect and record `Chat locale` on first workspace command).
1. **Trivial lane:** if `INDEX.md` carries the canonical `Trivial: <description>, duplicate-scan clean,
   Risk=P2` line (`references/risk.md`), skip steps 2–4 — do not invoke `:plan`; make the change,
   run the nearest test/lint, and log it on that INDEX line.
   Otherwise run `/dev-workflow:check <Ticket> [slug] G5` for awareness.
2. If it PASSes, build from the existing `04-plan.md` as normal.
3. If it FAILs because `04-plan.md` doesn't exist yet (standalone `:build` call, no `:plan` run),
   **invoke `:plan` yourself** first — per the composition model, `:build` pulls in the stage it
   needs rather than improvising an implementation with no recorded task breakdown. `:plan` itself
   self-analyzes the ticket when spec/clarify are also missing, so this still works with zero
   upstream artifacts; it just means every task/decision downstream gets marked
   `Source: self-analyzed (no upstream artifact)`.
4. If it FAILs because a plan exists but a clarify claim is still OPEN/unconfirmed, surface that
   gap and prefer routing to `:clarify`/`:confirm` over silently guessing the decision — this is
   the one case where "self-analyze and continue" is the wrong call, since a real open question
   was already raised and left unanswered, not simply skipped.

## Steps

Implement from a plan — either the confirmed one on disk, or the one `:plan` just produced
(confirmed or self-analyzed) per the precondition above.
Read `references/task-isolation.md` — log **only** into `worklogs/<Ticket_ID>/` for this ticket.
No Ticket ID given → follow `references/task-isolation.md` "No Ticket ID given": proceed with
this stage normally; only derive an `adhoc-<slug>` worklog name once a decision actually needs
persisting, not before.
Print `project=… ticket=<id-or-adhoc-slug-or-empty>… worklog=… locale=…` at start.

**Baseline check before editing:** run the targeted test or typecheck command from `04-plan.md` / `PROJECT.md` once before touching code so pre-existing failures are never misread as regressions or fake RED proof.

**Use TDD, Anti-Drift Guardrails & Mode-Appropriate Execution (required, regardless of what's installed).**
Read `references/parallel-dispatch.md`, `references/model-routing.md`, and `references/agent-guardrails.md`. Every task/mini-task in `04-plan.md` MUST preserve all 5 invariants (rules/scope, flow/state, business logic, sibling features, UI/UX) and never improvise around blocked contracts:
- Run `bin/mini-task.sh route --tasks N --avg-lines L --complexity <low|med|high> --risk <P0|P1|P2>` and follow its `dispatch=` output (thresholds live in the script):
  - If `dispatch=solo-inline`: run sequential TDD slices directly into `05-impl-log.md` (`**RED command + failure excerpt:**`, `**Why RED proves the missing behavior:**`, `**GREEN result:**`) and hand off to one isolated `:review` (skip per-task worker/mini-reviewer spawn tax).
  - If `dispatch=micro-batch`: batch tiny edits into 1 worker; record packets or `05-impl-log.md` slices.
  - If `dispatch=parallel-workers`:
    1. Ensure `shared-context.md` (`bin/mini-task.sh init <Ticket>`) freezes contracts, `file:line-range` targets, verified commands, and reused helpers **before** dispatching Wave 1.
    2. Spawn Builder subagents concurrently per Wave with host-appropriate model tiers (`agy`: `flash_lite`/`flash`/`pro`; `claude`: `haiku`/`sonnet`/`opus`; `codex`/`cursor`: `inherit` unless `DEV_WORKFLOW_MODEL_T1..T3` are set), passing only the compact micro-brief + `shared-context.md` path.
    3. **Mandatory Independent Peer Review (before handoff):** for every `P0`/`P1` delegated task/mini-task (and per-Wave for `P2` low-complexity waves), dispatch an **isolated Reviewer subagent** (`--stage mini-review`) reading only `shared-context.md` contracts, `Owned files` diff, and packet `RED`/`GREEN` to hunt bugs (`500`/nil, `missing`, `injection`, `case`, weak assertions). Any bug must be fixed + re-verified before `Review verdict: PASS` and `bin/mini-task.sh verify` (`<= 6`-line return).
    4. After each Wave, run `bin/mini-task.sh verify-dir <worklog>/mini-tasks` (auto-escalate via `--retry 2` on failure) and `bin/mini-task.sh merge <Ticket> [--sha <sha>]` so `Shared discovery` feeds downstream waves and verified slices populate `05-impl-log.md`. Then run global regression + static checks before closing G6.

**Watch for RED-for-the-wrong-reason on validation-throwing functions specifically.** When a task
adds a function that validates by throwing (`TypeError` on bad input, etc.), the *first* RED run
before the function exists at all can throw a "not a function" / reference error that happens to
satisfy `assert.throws(SameErrorType)` — the test goes red, but not because validation ran and
caught something; it's red because the function is missing. Read the RED failure's actual message,
not just its color, before writing "why RED proves the missing behavior" — a coincidentally-typed
error is not proof the validation logic exists yet.

Also invoke the `tdd` skill for a more thorough red-green-refactor treatment (tracer bullet,
incremental loop, refactor discipline, project test patterns) on top of the required cycle above — it
does not replace it. **Skip tdd's "Planning" approvals here:** `04-plan.md` and the confirmed scope
already are that approval, so do not add a stop; a real interface or scope gap routes to `:plan`/`:clarify`.
dev-workflow installs `tdd` automatically if it isn't already present.
**Anti-mock-drift & runtime trap guards:** follow `domain-knowledge/conventions.md` if present. Mock only external boundaries (3rd-party HTTP/clock/mail) — never mock the unit under test or invent unverified FE/BE payload shapes. Queries, scopes, and migrations are tested against the project's test DB (or an in-memory equivalent), not a mocked ORM.
**Negative control (P0/P1, required):** after GREEN, temporarily remove or invert the new guard/condition and re-run the test — it must go RED for the stated reason; restore and re-run GREEN. Record it as `**Negative control:**` in the slice. A test that stays green with the fix removed proves nothing. Before finishing, verify UTC/timezone, Decimal/integer money (never float), idempotency/DB transaction scope (no external HTTP inside open DB transactions), and UI double-submit/abort cleanup.
**Commit policy:** commit the verified slices, then fill **Commit SHA** (`git rev-parse HEAD`) at
the top of `05-impl-log.md` and tick both `## Diff hygiene & static checks` boxes — the SHA is the real commit the PASS claim is made
against (and **Multi-repo SHAs** if >1 repo touched) — required for P0/P1/`--strict`, same bar as
G8's test evidence. A PASS recorded with no SHA, or against a stale one, is not verifiable evidence.
Before closing G6, run `bin/diff-hygiene.sh` (zero secrets, debuggers, or `.only`/`fit`), scan `git diff` for unused imports and unrelated edits, then run the repo's `typecheck` / `lint` / `build` and impacted regression suite from `04-plan.md` / `PROJECT.md`.
Do not edit another ticket’s impl log or reuse its PASS marks.
Run `/dev-workflow:check <Ticket> [slug] G6` before any G6 PASS claim.
Coverage gaps, failing tests, or missing/stale Commit SHA keep build FAIL.
Never invent PASS; never invent a confirmed decision — a self-analyzed plan may proceed to code,
but a clarify claim someone already flagged OPEN may not be silently resolved by `:build`.
Chat in user language (`references/locale.md`).

## 9/10 controls

For every task record the RED command/failure, why it proves missing behavior, GREEN command/result,
and files changed. Existing-green tests do not prove TDD. New scope or a contradicted confirmed claim
routes upstream; never edit AC to fit code.
