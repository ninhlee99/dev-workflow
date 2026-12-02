---
name: clarify
description: >-
  Diff new spec vs running business; ask a short numbered list of open questions;
  user answers free-text in one message, AI matches answers to claims itself.
argument-hint: "[Ticket ID] [free-text answers when resuming] — find open questions against existing business; record decisions in the worklog. Ticket ID optional, derived if omitted"
arguments: [ticket_id, confirm_text]
disable-model-invocation: false
---

# /dev-workflow:clarify

Apply `references/skill-quality.md` and the type dispatch in `references/stage-contract.md`.

Apply `references/locale.md` (auto-detect and record `Chat locale` on first workspace command).

No Ticket ID given → follow `references/task-isolation.md` "No Ticket ID given": proceed with
this stage normally; only derive an `adhoc-<slug>` worklog name once a decision actually needs
persisting, not before.

Compare spec to running behavior and force decisions.

**Read `Type:` from INDEX.md (or `01-intent.md`) before investigating anything.** Each Type has its
own strategy in `references/ba-integrity.md` — route→controller→service tracing is the **Bug**
procedure only. Missing/unset `Type:` (e.g. standalone call without `:spec`) → classify it yourself
per "Classify the ticket first", record `Type:` and a minimal Risk in INDEX.md with
`Source: self-analyzed (no upstream :spec)`. Never guess a default.

Follow `references/clarify-check.md` (5 steps: read spec+risk, investigate by Type, write claims,
write questions, ask/match/echo/re-ask; it also shows what a claim looks like). For `Type: Bug`, if
static reading leaves a cause `INFERRED`, run a quick executable check (minimal repro test or
read-only query) to make it `OBSERVED` before asking. Write `03-clarify-report.md` and
`03-qa-log.md`; `references/clarify-readme.md` holds the static G2 rules — read, don't copy.
Classify claims MATCH/NO/UNCLEAR. Every `INFERRED` claim gets a 1-line blast-radius note ("if wrong,
what breaks?"); data loss, authz, or API breakage → promote it to an open question.

**Fast path.** A claim may cite `01-intent.md`'s answer as its MATCH evidence only when it is a
near-identical restatement of behavior already running in the codebase (same shape as a sibling,
no new state, error class, consumer, or unprecedented domain rule). Anything new gets the full
report even if intent already answered it — the reasoning trail matters later. Unsure → full
report. When every claim qualifies: still write both artifacts (report = one line per claim citing
`01-intent.md`; minimal qa-log), skip the ask/echo below. Any NO/UNCLEAR, or a MATCH needing new
evidence → full process for that claim.

## Ask once, in plain language — not a form to fill out

First run the **multi-angle BA pass** (`references/ba-integrity.md`: user-facing / data-state /
consumer) on every non-MATCH claim so the first question is already the sharp one. Then:

1. List all non-MATCH claims as a short numbered list — one line each, sharpest question plus a
   recommended answer (the `grilling` instinct; dev-workflow installs `grilling` if missing). The
   evidence table stays in `03-clarify-report.md`.
2. The user answers in **one free-text message** — any order, several claims per sentence, some
   skipped. Never require IDs or a fixed format.
3. Match fragments to claims, then **echo the matches before writing anything**, one line per claim
   (`#3 → "delete cascades to applications" (NO→will-fix)`, `#5 → skip, unanswered`). Don't wait
   if the user moves on uncontested; a correction overrides your read — re-echo that item.
4. Once matches stand, write each `Decision`, `Owner`, `Date`, `Source: user-message` into
   `03-clarify-report.md`/`03-qa-log.md`.
5. Re-ask only the unmatched/ambiguous **remainder**, renumbered, same format, until every
   non-MATCH claim has a decision or explicit WAIVE.

The per-claim MATCH/NO/UNCLEAR bar is unchanged; only how answers are collected differs. The echo
keeps `Source: user-message` honest. A genuinely hard claim may fall back to the `grilling` skill's
one-at-a-time walk — the exception, not the default.

## Gates

A claim that can't be written as one file:line-checkable sentence is itself the ambiguity to
surface — never force-fit MATCH. Never guess claim decisions. Code alone may be `OBSERVED` but never
MATCH without an intent source or a quoted project-baseline decision. Before PASS, print the claim
inventory by Type, evidence/truth label, uncovered consumer/encoding search, and unresolved items.

Any OPEN/UNCLEAR keeps G2/G5 FAIL; `:confirm` won't record a phrase over it and `:plan`/`:build`
route back here. **Report G2 and G5 as two separate lines**, never one "clarify PASS": G2 = every
non-MATCH claim has decision/owner/date; G5 = every `03-qa-log.md` entry closed. G2 can PASS with
G5 FAIL — e.g. `G2: PASS (4/4 claims decided) · G5: FAIL (1 open Q — #3)`.
