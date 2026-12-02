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

Same pipeline, gates, and evidence bar as calling every `/dev-workflow:<stage>` by hand in order —
this stage only reduces **how often the user is interrupted**. Nothing here weakens G0–G9/AUDIT;
each dispatched stage owns its real PASS/FAIL. Call a named stage directly only for manual control.

**Load references per step, not up front** — each step names what it reads; don't pre-read later
steps' files.

## Step 0 — preflight and routing

Reads: `references/project-root.md`, `references/locale.md`, `references/task-isolation.md`,
`references/epic-signal.md`.

- Apply `locale.md`: auto-detect from message/env, store `Chat locale` in
  `domain-knowledge/INDEX.md`, prepend a one-line switch hint on first workspace use (block a turn
  only when there is zero clue).
- No Ticket ID → `task-isolation.md` "No Ticket ID given": proceed; derive `adhoc-<slug>` only when a
  stage must persist something.
- Print `project=<slug> home=<path> ticket=<id-or-adhoc-slug-or-empty> worklog=<path-or-none> locale=<code>`.
- Run `bin/check-workspace.sh` once; FAIL → fix layout before gates.
- The worklog is **only** `worklogs/<Ticket_ID>/` — never mix tickets. Create it with
  `bin/worklog-init.sh <Ticket_ID> [--project <slug>] [--type ...] [--risk ...]`, not by hand.
- **Epic check:** apply `epic-signal.md` during step 1's investigation, before the question list
  balloons (that file alone owns the signal and backstop). Otherwise it is one ticket, any size.
- **Never silently mutate `domain-knowledge/`.** G0 FAIL because it is missing on a fresh repo → ask
  once (in `Chat locale`) to run a fast 60s `:learning` bootstrap (`PROJECT.md` + `Verified
  commands` + skeleton), then continue into step 1. Exists but stale/contradicted → stop and tell the
  user to run `:coaching`, then `:start` again.

## Step 1 — one deep analysis pass, before asking anything

Reads: `references/ba-integrity.md`, `references/risk.md`. A shallow pass here is what forces
repeated question rounds mid-build — do not shortcut it to reach code.

1. Classify `Type:` and run **that type's strategy** (`ba-integrity.md`). For Bug, turn an
   `INFERRED` root cause into `OBSERVED` with a read-only probe or minimal repro before asking.
   **Refactor routes differently regardless of size:** if every claim is provably
   behavior-preserving, say so once and go straight to `:build <Ticket>`, writing a minimal
   `Type: Refactor` header in `02-spec.md` + `INDEX.md` so G1 stays valid. Any claim that isn't →
   normal steps.
2. Run the duplicate-scan (`ba-integrity.md` "Duplicate-scan") for every Type/Risk.
3. Set Risk (`risk.md`). Money/authz/PII/legacy → P0, and **P0 always gets the full stop-by-stop
   flow**, never the collapsed one.
4. Run the multi-angle BA pass on every claim that isn't a clean MATCH against an independent
   source: "if the user answers literally, would I immediately need a second question?" → fold it in.
5. Ask only what needs the user or a named authority (NO/UNCLEAR claims, ambiguous requirements,
   PM-only decisions). High-confidence INFERRED claims backed by a real analog, independent MATCHes,
   and mechanical task breakdowns proceed — record the inference and evidence so the user can
   correct it later.

**Fast-path** (`risk.md` "Single source for 'skip ceremony'", applied early). Risk=P2 or
Type=Refactor → check `risk.md` "Trivial" first:

- **Trivial matches** → don't ask. Run `:build <Ticket>`, write the canonical INDEX line
  (`Trivial: <description>, duplicate-scan clean, Risk=P2`), then report (exact text in `risk.md`).
- **Otherwise** offer the shortcut once in `Chat locale` and wait, e.g. `"Việc này nhỏ, không đổi
  hành vi (Risk=P2 candidate) — chạy :build <Ticket> luôn (tự phân tích, bỏ qua spec/clarify)? Nói
  'full pipeline' nếu bạn muốn qua đủ từng gate."`

Never offer either path when the ticket touches money/authz/PII/legacy or changes user-visible
behavior/API contract — dispatch the full flow.

## Step 2 — the one stop (skipped only by the fast-path)

One message containing: verdict (Type, Risk, one-paragraph scope); every applicable
`ba-integrity.md` "actively look for" finding, said plainly; the numbered open questions from
step 1.5 in sharpest form with a recommended answer each; and what runs automatically afterwards
(spec → clarify → confirm → plan → build → isolated review → fix if needed → test → check; for P1, a
pre-drafted ship + audit summary for one final sign-off).

The user replies once in free text; match/echo/re-ask exactly as `skills/clarify/SKILL.md` "Ask
once, in plain language". For **P1/P2**, say they may add agreement + name (`"1a, 2b — ok <tên>"`) to
authorize G3 in the same reply.

**This is the only planning-phase stop for P1/P2.** Re-open discussion mid-build only for what
step 1 could not have found (a contradicted confirmed claim, scope discovered in code) — `:build`
already routes upstream instead of guessing then.

## Step 3 — confirm

Dispatch `skills/confirm/SKILL.md`. If the step-2 reply included agreement + a human name (P1/P2,
never P0), compose `CONFIRM G3: <Ticket> <Name> <YYYY-MM-DD>`, show it once in the transition line,
write `INDEX.md` + `03b-human-confirm.md`, and continue into `:plan`. Otherwise wait. Risk=P2: offer
`:confirm`'s P2 skip in the same message (send the name, or say "skip").

## Step 4 — run to the next real stop, without re-asking settled things

Reads: `references/workflow.md` ("Stage order", "Phase grouping"), `references/parallel-dispatch.md`,
`references/model-routing.md`. Dispatch in "Stage order" (not restated here). Every stage still does
its full work (TDD, isolated review, static checks + regression suite, real checker run); only the
typing of the next command is removed.

- **Execution mode:** run `bin/mini-task.sh route` and follow its `dispatch=` output — never restate
  its thresholds. `solo-inline` → sequential TDD into `05-impl-log.md` + one isolated `:review`.
  `parallel-workers` → `bin/mini-task.sh init` (`shared-context.md`), `dag-check`, disjoint Waves,
  per-task `--stage mini-review` + `verify`, then `merge`.
- **Phase checkpoints:** after G3 and after G6 keep only `INDEX.md`, `shared-context.md`, `04-plan.md`
  in focus; rely on disk artifacts, not prose history.
- **Isolate `:review`:** with subagent support, run it in a fresh context given only `02-spec.md`,
  `03-clarify-report.md`, `04-plan.md`, `05-impl-log.md`, `02b-security.md` (P0) and `git diff` —
  never `:build`'s reasoning — on `T3-PRO` for P0/P1, `T2-STD` for P2.
- **Closed verify loop (Harness² Level-1):** run `bin/diff-hygiene.sh` + checks with
  `DEV_WORKFLOW_TELEMETRY=1`. Clear in-scope P0/P1 review defects → `Propose → Probe → Compose`
  through `:fix`, re-run `:review` + `:test` (max 2 auto-fix passes; log `fix_loop` via
  `bin/experience-log.sh` if pass 2 runs, `clarify_round2` if step 2 needed a second round). Still
  P0/P1 → stop for the human. Mid-ticket, update only project `domain-knowledge/` — never plugin
  gates or `skills/`.

Print each stage's verdict/evidence as it completes, grouped by "Phase grouping". You enforce this
order by following it; `check-gates.sh` only verifies artifacts. Dispatching `:build` here always
goes through `:plan` (and `:plan` through `:spec`/`:clarify`) — except the Trivial and Refactor
routes above.

Stop immediately on: a P0/P1 finding still OPEN after 2 `:fix` passes or needing a scope/business
decision; `:build`/`:plan` hitting a clarify claim flagged OPEN that step 1 missed; any gate FAIL
that isn't P2-soft.

## Step 5 — ship and audit handoff

- **P0:** `:ship` (G9) and `:audit` (AUDIT) stay separate manual stops; report check PASS and hand
  back `/dev-workflow:ship <Ticket>`.
- **P1/P2:** after `:check` (G8) PASS, pre-fill `07-ship.md` (never push or merge), run
  `check-gates.sh <Ticket> --min G9 --strict`, then `:audit` in a fresh isolated subagent (or record
  the P2 optional skip) and present **one combined ship + audit summary**. One reply
  (`"ship <tên>"`) records `AUDIT CONFIRM:` and runs `--min AUDIT --strict` (P2 skipping AUDIT:
  `--min G9 --strict`).

## Forbid

- Skipping step 1's investigation to reach step 2 faster.
- Treating fewer stops as license to lower any gate's evidence bar — `check-gates.sh` stays the
  source of truth.
- Auto-composing a `CONFIRM G3:` line the user never agreed to.
- Running a P0 at P1/P2 speed — P0 keeps dual CONFIRM, no G3/G8 WAIVE, CI-native evidence.
- Absorbing an owning stage's responsibility or continuing past a human/failed gate.
