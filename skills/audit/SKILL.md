---
name: audit
description: >-
  Eight-pair semantic coherence audit after check-gates.sh --min G9 --strict PASS.
  Cross-checks worklog artifacts against each other (Decision vs Proposal,
  Rollback vs Migration, etc) — catches content that is structurally valid
  but logically wrong, which regex/awk gates cannot see. Use before treating
  ship as final.
argument-hint: "<Ticket ID> Run after check --min G9 --strict PASS — cross-check worklog coherence before ship is final"
arguments: [ticket_id]
disable-model-invocation: false
---

# /dev-workflow:audit

Apply `references/skill-quality.md`; a missing, UNCLEAR, or INCOHERENT pair can never PASS.

Apply `references/locale.md` (auto-detect and record `Chat locale` on first workspace command).

Verify the worklog's own claims agree with each other — not a second code review, not a second
clarify check. Both of those must already have structurally passed.

## Precondition

Refuse to run if `check-gates.sh <Ticket> --min G9 --strict` (for P0/P1; `--min G9` for P2/Refactor) has not exited 0. Print the command
and ask the user to run it first if unclear.

**Small-P1 exception.** Check `references/risk.md` "Small-P1 audit exception" first. If Risk=P1
and the ticket meets every condition there (single file/module, no new API/route/schema, no new
user-visible state), say so once in the user's `Chat locale` and offer the skip (e.g. in `Chat locale`:
`"Small ticket eligible for Small-P1 exception — mark 'Small-P1: eligible' in INDEX.md and run check --min AUDIT (without --strict) to record, or run full AUDIT?"`). Wait for the answer; never decide silently. Risk=P0 never
gets this exception regardless of diff size — proceed to full AUDIT below for P0, and for any P1
that doesn't meet the exception or where the user chose full AUDIT anyway.

## Steps

1. When the host supports subagents, prefer running C1–C8 cross-checking in an **isolated subagent / fresh context** reading only `references/audit.md` and `02-spec.md` through `07-ship.md` (no build/review conversation bias).
2. Read `references/audit.md` in full — 8 coherence pairs (C1–C8), verdict rules, anti-patterns.
3. Load `02-spec.md` through `07-ship.md` for the ticket.
4. For each pair, quote both sides verbatim before judging (`COHERENT`/`INCOHERENT`). No quote → no verdict. For C2–C4, inspect the named assertion/result; topical filename similarity is insufficient. For C3, run `git diff --name-only <base>..HEAD` and check every Coverage-map `Test path` is in it; a path that isn't needs a quoted assertion proving it already covers the new AC, or C3 is INCOHERENT. For absent triggers (`C5` when `Has migration? No`, `C6` when `Flag name: N/A`, `C8` when zero findings triaged), tick `☑ N/A` with a concrete `**REASON:**` (≥8 chars) — no fake quote pairs required.
5. Fill `templates/08-semantic-audit.md` → worklog `08-semantic-audit.md`. Every pair's verdict and
   reasoning go in that pair's `**VERDICT:**`/`**REASON:**` bullet lines specifically — not the
   quoted-evidence table above them. The template shows the exact required bullet headers; use them
   verbatim rather than paraphrasing, since `check-gates.sh` looks for those literal words.
6. Any `INCOHERENT` → print routing table (which stage owns the fix), log telemetry
   (`bin/experience-log.sh record --kind audit_incoherent --project <slug> --ticket <Ticket> --pattern "<pair>" --gap "<reason>"`),
   and stop; do not silently patch `08-semantic-audit.md` to make it pass.
7. Any `UNCLEAR` → ask user directly; do not guess a verdict.
8. When every pair is `COHERENT` or explicit `N/A` with reason, the audit is **AI-complete**, not
   final — ask the human sign-off: `AUDIT CONFIRM: <Ticket> <name> <YYYY-MM-DD>`, same anti-forge
   naming rule as G3 (no AI/tool names). Write it to `08-semantic-audit.md` Sign-off section.
9. Only after human sign-off is recorded, run `check-gates.sh <Ticket> --min AUDIT --strict`; exit 0
   is required before Result PASS or a ship-final claim.

## Why human sign-off is required here specifically

An AI verdict on its own audit is the same blind spot this whole stage exists to catch, one level
up: nothing stops the AI from quoting real text but reasoning dishonestly, or rubber-stamping
COHERENT under time pressure. `:confirm` (G3) already established that business decisions need a
real human phrase, not an AI's word for it — semantic audit is a judgment call of the same kind
(is this rollback actually safe?), so it gets the same anti-forge treatment, not a lighter one.

## Refuse

- Running before G9 structural PASS
- Writing a verdict without both quoted sides
- Marking Result PASS without the human `AUDIT CONFIRM:` phrase recorded
- Treating this as `:review` or `:clarify` re-run (different stages, different question)
