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

Same pipeline, gates, and evidence as running every stage by hand — only **user interruptions**
drop; each stage owns its real PASS/FAIL. **Load references per step** ("Reads:"), never up front.

## Step 0 — preflight and routing

Reads: `references/project-root.md`, `references/locale.md`, `references/task-isolation.md`,
`references/epic-signal.md`.

- Apply `locale.md`: auto-detect from message/env, store `Chat locale` in
  `domain-knowledge/INDEX.md`, prepend a one-line switch hint on first workspace use (block a turn
  only when there is zero clue).
- No Ticket ID → `task-isolation.md` "No Ticket ID given": proceed; derive `adhoc-<slug>` only when a
  stage must persist something.
- Print `project=<slug> home=<path> ticket=<id-or-adhoc-slug-or-empty> worklog=<path-or-none> locale=<code>`;
  run `bin/check-workspace.sh` once (FAIL → fix layout before gates).
- The worklog is **only** `worklogs/<Ticket_ID>/` — never mix tickets. Create it with
  `bin/worklog-init.sh <Ticket_ID> [--project <slug>] [--type ...] [--risk ...]`, not by hand.
- **Epic check:** apply `epic-signal.md` during step 1's investigation, before the question list
  balloons (that file alone owns the signal and backstop). Otherwise it is one ticket, any size.
- **Never silently mutate `domain-knowledge/`.** G0 FAIL because it is missing on a fresh repo → ask
  once (in `Chat locale`) to run a fast 60s `:learning` bootstrap (`PROJECT.md` + `Verified
  commands` + skeleton), then continue into step 1 (on no → stop, point to `:learning`). Exists but stale/contradicted → stop and tell the
  user to run `:coaching`, then `:start` again.

## Step 1 — one deep analysis pass, before asking anything

Reads: `references/ba-integrity.md`, `references/risk.md`. A shallow pass here is what forces
repeated question rounds mid-build — do not shortcut it to reach code.

1. Classify `Type:` and run **that type's strategy** (`ba-integrity.md`). For Bug, turn an
   `INFERRED` root cause into `OBSERVED` with a read-only probe or minimal repro before asking.
   **Refactor routes differently regardless of size, but not for P0** (check `risk.md` "How to
   choose" before taking this route; P0 runs every stage): if every claim is provably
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

- **Trivial matches** → don't ask. Write the canonical INDEX line (`Trivial: <description>, duplicate-scan clean, Risk=P2`) first, then run `:build <Ticket>` and report (exact text in `risk.md`).
- **Otherwise** offer the shortcut once in `Chat locale` and wait, e.g. (translated to `Chat locale`): `"Small, non-behavioral change (Risk=P2 candidate) — run :build <Ticket> directly (self-analyzed, skipping spec/clarify)? Say 'full pipeline' if you want every gate."`

Never offer either for money/authz/PII/legacy or user-visible/API changes — run the full flow.

## Step 2 — the one stop (skipped only by the fast-path)

One message containing: verdict (Type, Risk, one-paragraph scope); every applicable
`ba-integrity.md` "actively look for" finding, said plainly; the numbered open questions from
step 1.5 in sharpest form with a recommended answer each; and what runs automatically afterwards
(spec → clarify → confirm → plan → build → isolated review → fix if needed → test → check; for P1, a
pre-drafted ship + audit summary for one final sign-off).

The user replies once in free text; match/echo/re-ask exactly as `skills/clarify/SKILL.md` "Ask
once, in plain language". For **P1/P2**, say they may add agreement + name (`"1a, 2b — ok <tên>"`) to
authorize G3 in the same reply.

**The only planning-phase stop for P1/P2.** Re-open mid-build only for what step 1 could not have
found (contradicted claim, scope found in code) — `:build` routes upstream then.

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
  `micro-batch` → batch 2–4 low-complexity edits (`<= 15` lines) into 1 worker.
  `parallel-workers` → `bin/mini-task.sh init` (`shared-context.md`), `dag-check`, disjoint Waves,
  per-task `--stage mini-review` + `verify`, then `merge`.
- **Phase checkpoints:** after G3/G6 keep only `INDEX.md`, `shared-context.md`, `04-plan.md` in focus.
- **Isolate `:review`:** with subagent support, run it in a fresh context given only `02-spec.md`,
  `03-clarify-report.md`, `04-plan.md`, `05-impl-log.md`, `02b-security.md` (P0) and `git diff` —
  never `:build`'s reasoning — on `T3-PRO` for P0/P1, `T2-STD` for P2.
- **Closed verify loop (Harness² Level-1):** run `bin/diff-hygiene.sh` + checks with
  `DEV_WORKFLOW_TELEMETRY=1`. Clear in-scope P0/P1 review defects → `Propose → Probe → Compose`
  through `:fix`, re-run `:review` + `:test` (max 2 auto-fix passes; log `fix_loop` via
  `bin/experience-log.sh` if pass 2 runs, `clarify_round2` if step 2 needed a second round). Still
  P0/P1 → stop for the human. Mid-ticket, update only project `domain-knowledge/` — never plugin
  gates or `skills/`.

Print each verdict as it completes, grouped by "Phase grouping". You enforce the order;
`check-gates.sh` checks artifacts. `:build` always goes through `:plan` (and `:spec`/`:clarify`) —
except the Trivial and Refactor routes.

Stop immediately on: a P0/P1 finding still OPEN after 2 `:fix` passes or needing a scope/business
decision; `:build`/`:plan` hitting a clarify claim flagged OPEN that step 1 missed; any gate FAIL
that isn't P2-soft.

## Step 5 — ship and audit handoff

- **P0:** `:ship` (G9) and `:audit` (AUDIT) stay separate manual stops; report check PASS and hand
  back `/dev-workflow:ship <Ticket>`.
- **P1/P2:** after `:check` (G8) PASS, pre-fill `07-ship.md` (never push or merge), run
  `check-gates.sh <Ticket> --project <slug> --min G9` (`--strict` for P1; omit `--strict` for P2/Refactor when optional gates were skipped), then check `references/risk.md` "Small-P1 audit exception" (if eligible, mark `Small-P1: eligible` in `INDEX.md` and offer the skip; otherwise run `:audit` in a fresh isolated subagent, or record
  the P2 optional skip) and present **one combined ship + audit summary**. One reply
  (`"ship <tên>"`) authorizes `AUDIT CONFIRM:` under the same rule as `skills/confirm/SKILL.md` steps 3–5
  (compose `AUDIT CONFIRM: <Ticket> <Name> <YYYY-MM-DD>`, show it back once, forbidden names apply,
  write only if uncontested; a bare "ship" with no name → ask, never fill it in), then runs `--min AUDIT --strict` (P2 skipping AUDIT:
  `--min G9`).

## Forbid

Skipping step 1's investigation; lowering any gate's evidence bar for fewer stops
(`check-gates.sh` stays the truth); auto-composing a `CONFIRM G3:` the user never gave; running P0
at P1/P2 speed (P0 keeps dual CONFIRM, no G3/G8 WAIVE, CI-native evidence); absorbing an owning
stage's job or continuing past a human/failed gate.
