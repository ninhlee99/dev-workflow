---
name: start
description: >-
  Default entry point. One deep analysis pass, one collapsed confirm, then
  continuous dispatch through the pipeline to the first genuine stop (a
  P0/P1 finding, an unresolved clarify claim, or ship/audit — always manual).
  Use /dev-workflow.
argument-hint: "[Ticket ID] [ticket URL] [spec path or paste] — analyze once, ask once, then run to the first real stop; Ticket ID optional, derived if omitted"
arguments: [ticket_id, url_or_path, extra]
disable-model-invocation: false
---

# /dev-workflow

Apply `references/skill-quality.md` and dispatch exclusively from `references/stage-contract.md`.

## What this is, in one line

Same pipeline, same gates, same evidence bar as calling every
`/dev-workflow:<stage>` command by hand in order — the only thing this stage
optimizes is **how many times the user is interrupted**, not what gets
verified or skipped. Nothing here weakens G0–G9/AUDIT; each stage it dispatches
still owns its own real PASS/FAIL. Prefer this over calling stages one at a
time by hand; call a named stage directly only when you want manual control
of one specific step.

## Step 0 — preflight and routing

Read `references/workflow.md`, `references/project-root.md`,
`references/locale.md`, `references/task-isolation.md`,
`references/epic-signal.md`.
Apply `references/locale.md` (auto-detect language from message/env, store `Chat locale` in
`domain-knowledge/INDEX.md`, and prepend a one-line switch hint on first workspace use instead of
blocking a turn unless zero clue exists).
If no Ticket ID was given, follow `references/task-isolation.md` "No Ticket ID
given" — proceed regardless; only derive an `adhoc-<slug>` name once a stage
actually needs to persist a decision/worklog, not before.
Resolve and print `project=<slug> home=<path> ticket=<id-or-adhoc-slug-or-empty> worklog=<path-or-none> locale=<code>`.
Run `bin/check-workspace.sh` once; FAIL → fix layout before gates.
Ensure worklog is **only** `worklogs/<Ticket_ID>/` — never mix another ticket. Run `bin/worklog-init.sh <Ticket_ID> [--project <slug>] [--type ...] [--risk ...]` once a worklog is needed instead of hand-writing boilerplate templates.

**Epic check.** Read `references/epic-signal.md` and apply it now, while
running step 1's investigation below, before the question list visibly
balloons — this file is the only source for the signal and the numeric
backstop; do not restate either here.

Otherwise this is one ticket (any size) — continue below.

**`:start` never silently mutates `domain-knowledge/` on its own.** If G0 FAILs because `domain-knowledge/` is completely missing on a fresh repo, ask once in the user's `Chat locale` whether to run a fast 60s `:learning` bootstrap (`PROJECT.md` + `Verified commands` + skeleton `domain-knowledge/`) and continue straight into Step 1. If `domain-knowledge/` already exists but is stale/contradicted, **stop and tell the user** to run `:coaching` first, then call `:start` again.

## Step 1 — one deep analysis pass, before asking anything

This is the step that makes stopping-once possible later — do not shortcut
it to get to code faster; a shallow pass here is exactly what forces a
second, third, fourth round of questions mid-build, which is what this step
exists to prevent.

1. Classify `Type:` (Bug / New feature / Spec change / Requirement change /
   Refactor — `references/ba-integrity.md`) and run **that type's actual
   investigation strategy** — reproduce-and-trace for Bug, closest-analog
   survey for New feature, before/after-and-every-consumer for Spec change,
   every-encoding for Requirement change, no-behavior-change-claim +
   coverage-check for Refactor. For `Type: Bug`, if static code reading leaves
   the root cause `INFERRED`, run a quick read-only probe or minimal
   reproduction check now to turn it into `OBSERVED` before asking the user.
   Do not skip straight to writing tasks.

   **Type=Refactor routes differently, regardless of size.** If every claim
   in the ticket is provably behavior-preserving (`ba-integrity.md`
   "Refactor" section), say so once and route straight to `:build <Ticket>`
   (recording a minimal `Type: Refactor` header in `02-spec.md` + `INDEX.md` so
   G1 stays valid while skipping clarify/confirm/plan ceremony). The moment any
   claim isn't provably behavior-preserving, it falls back to normal steps below.
2. Run the duplicate-scan (`ba-integrity.md` "Duplicate-scan") regardless of
   Type/Risk — same text/logic elsewhere is a real question, not an
   afterthought.
3. Set Risk per `references/risk.md`. If it touches money/authz/PII/legacy →
   P0, and **P0 always gets the full stop-by-stop flow below, never the
   collapsed one** — this step's speed is for P1/P2, not a way to rush a P0
   change.
4. Run the multi-angle BA pass (`ba-integrity.md` "Multi-angle BA pass" —
   user-facing / data-state / consumer angles) on every claim that isn't a
   clean MATCH against an independent source. The test from that section
   applies at full strength: *"if the user answers this literally as asked,
   would I immediately need to ask a second question?"* — if yes, fold it
   into the same question now.
5. Identify what genuinely cannot be resolved without the user or a named
   business authority — a NO/UNCLEAR claim, an ambiguous requirement, a
   decision only a PM/domain owner can make. Everything else — an
   INFERRED-with-high-confidence claim backed by a real analog, a MATCH
   against independent evidence, a mechanical task breakdown — proceed on
   without asking; record the inference and its evidence so the user can
   correct it later instead of being asked to pre-approve it now.

**Fast-path.** This is not a third skip criterion — it's `references/risk.md`'s
"Single source for 'skip ceremony'" table applied early, before the pipeline
starts, so the user picks once instead of discovering the soft-gate stage by
stage. If step 1's classification lands on Risk=P2 (see risk.md "How to
choose") or Type=Refactor (per `ba-integrity.md`), check `references/risk.md`
"Trivial" first:

- **Trivial matches** (P2, `<= 2 files`, `<= 15 lines`, purely non-behavioral copy/CSS/docs/comment,
  no public identifier/logic/schema/authz change, duplicate-scan clean, not a multi-file Refactor):
  skip the offer-and-wait below entirely. Run `:build <Ticket>` directly, log the one-line Trivial
  entry on INDEX, then report what was done — never ask first. See `references/risk.md` "Trivial"
  for the exact log line and report text.
- **Otherwise** (P2 or Refactor but not Trivial), say so once in the user's `Chat locale`
  and offer the matching shortcut instead of silently deciding for the user (e.g. in Vietnamese:
  `"Việc này nhỏ, không đổi hành vi (Risk=P2 candidate) — chạy :build <Ticket> luôn (tự phân tích,
  bỏ qua spec/clarify)? Nói 'full pipeline' nếu bạn muốn qua đủ từng gate."`). Wait for their answer.

Never offer either path if the ticket touches money/authz/PII/legacy or
changes user-visible behavior/API contract — neither qualifies for P2 or
Refactor, so dispatch the full flow below instead.

## Step 2 — the one stop (skipped only by the fast-path above)

Present, in a single message:
- Verdict: Type, Risk, one-paragraph scope.
- Every finding from `ba-integrity.md`'s "actively look for" list that
  applies (old-spec-vs-new conflict, documented-vs-actual mismatch,
  fix-only-patches-symptom) — say these plainly, not buried in a table.
- The numbered list of genuine open questions from step 1.5, sharpest form,
  with a recommended answer next to each — this list should be short
  precisely because step 1 already resolved everything resolvable without a
  human.
- What proceeds automatically once answered: spec → clarify →
  confirm → plan → build → isolated review → (fix if needed) → test →
  check (and for P1, pre-drafted ship + audit summary for one final sign-off).

User replies once, free text, any order — same matching/echo discipline as
`skills/clarify/SKILL.md` "Ask once, in plain language": echo the matches
before writing anything, re-ask only genuinely unmatched items.
For **P1/P2**, mention in the same prompt that the user may include agreement +
name (e.g. `"1a, 2b — ok <tên>"`) to authorize G3 in the same reply.

**This is the only planning-phase stop for P1/P2.** Once every question here
is resolved, do not re-open discussion mid-build unless build/review surfaces
something step 1's analysis could not have found (a contradicted confirmed
claim, new scope discovered only once code is touched) —
`skills/build/SKILL.md` already requires routing upstream rather than
guessing in that case; this does not override that safety, it just means the
*normal* path doesn't hit it.

## Step 3 — confirm

Once step 2's questions are resolved, dispatch `skills/confirm/SKILL.md`
directly. If the user's Step 2 reply already included agreement + their human
name (P1/P2 only, never P0), compose the exact `CONFIRM G3: <Ticket> <Name> <YYYY-MM-DD>`
line, show it once in the transition line, write `INDEX.md` + `03b-human-confirm.md`,
and proceed straight into `:plan` without forcing an extra stop (the user can
interrupt/correct if misread). Otherwise wait for their confirmation reply.

Risk=P2: still offer the existing skip (`skills/confirm/SKILL.md`'s P2 fast
path) in the same message as the line, so the user picks once: send the name,
or say "skip".

## Step 4 — run to the next real stop, without re-asking settled things

Dispatch in the order `references/workflow.md` "Stage order" defines (this
file does not restate that order — read it there so the two never drift).
Each stage still does its own required work in full (TDD, isolated diff review,
static checks + regression suite, real checker run) — nothing here shortens what an
individual stage owes; it only removes the *user* having to type the next
command each time.
- **Execution Mode, Parallel Waves & Model Routing (`references/parallel-dispatch.md`, `references/model-routing.md`):**
  run `bin/mini-task.sh route` and follow its `dispatch=` output — never restate its thresholds here. `solo-inline` runs sequential TDD directly into `05-impl-log.md` + one isolated `:review` (skipping worker spawn tax); `parallel-workers` uses `shared-context.md` (`bin/mini-task.sh init`), `bin/mini-task.sh dag-check`, disjoint Waves, per-task `--stage mini-review` + `bin/mini-task.sh verify`, and `bin/mini-task.sh merge`.
- **Phase Checkpoints (anti-bloat):** at Spec-locked (after G3) and Built (after G6), keep only `INDEX.md`, `shared-context.md`, and `04-plan.md` in active focus; rely on disk artifacts instead of re-reading prose history.
- **Isolate `:review`:** when the host supports subagents, invoke `:review` in a
  fresh subagent context passing only `02-spec.md`, `03-clarify-report.md`,
  `04-plan.md`, `05-impl-log.md`, `02b-security.md` (P0) and `git diff` (not `:build`'s reasoning) using `T3-PRO` for `P0`/`P1` (`T2-STD` for `P2`).
- **Closed verify loop (Harness² Level-1):** run `bin/diff-hygiene.sh` + checks with `DEV_WORKFLOW_TELEMETRY=1`;
  if `:review` finds clear, in-scope P0/P1 defects, run `Propose → Probe → Compose`
  through `:fix` and re-run `:review` + `:test` (max 2 auto-fix passes; log `fix_loop` via
  `bin/experience-log.sh` if pass 2 runs, or `clarify_round2` if Step 2 needed a second round;
  stop for human guidance if P0/P1 still remains). Only update project `domain-knowledge/`
  mid-ticket — never mutate plugin gates or `skills/`.
Print each stage's normal verdict/evidence as it completes, grouped by the phase from
`references/workflow.md` "Phase grouping" — this optimizes stop count, not visibility
into what happened.

This ordering is enforced by **you reading and following it**, not by a
script — `check-gates.sh` verifies each stage's *output artifact* is real,
and every individual stage is independently runnable (each self-analyzes
when its preferred upstream artifact is missing, see
`references/stage-contract.md`). Dispatching `:build` here always means
routing through `:plan` first (which routes through `:spec`/`:clarify`
first), not calling `:build` standalone and letting it self-analyze a plan
on the fly.

Stop immediately, mid-sequence, on any of:
- A P0/P1 review finding still OPEN after 2 `:fix` passes or needing scope/business decision.
- `:build` or `:plan` hitting a clarify claim someone flagged OPEN that step
  1 didn't (and per `skills/build/SKILL.md`, must not guess).
- Any gate FAIL that isn't P2-soft.

## Step 5 — ship and audit handoff

- **Risk=P0:** `:ship` (G9) and `:audit` (AUDIT) stay separate manual stops.
  Report check PASS and hand back `/dev-workflow:ship <Ticket>`.
- **Risk=P1/P2:** once `:check` (G8) PASSes, pre-fill `07-ship.md` (never push
  or merge), run `check-gates.sh <Ticket> --min G9 --strict` so G9 passes
  first, and then run `:audit` in a fresh isolated subagent (or record the P2
  optional skip note) so the user gets **one combined ship + audit summary**
  and can reply once (e.g. `"ship <tên>"` → records `AUDIT CONFIRM:` and runs
  `check-gates.sh --min AUDIT --strict`; or if P2 skips AUDIT, runs `--min G9 --strict`).

## Forbid

- Skipping step 1's real investigation to reach step 2's single stop faster —
  a shallow question list that needs a second round defeats the whole point.
- Treating "fewer stops" as license to lower evidence bars any gate already
  requires — `check-gates.sh` is unchanged and still the source of truth.
- Auto-composing a `CONFIRM G3:` line the user never actually agreed to; step
  3's simplification is about typing less, not proving less.
- Running this on a P0 ticket as if it were P1/P2 speed — P0 keeps every
  existing hard requirement (dual CONFIRM, no G3/G8 WAIVE, CI-native
  evidence).
- Absorbing an owning stage's responsibility or continuing past a
  human/failed gate.
