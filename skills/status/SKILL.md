---
name: status
description: >-
  Show domain-knowledge freshness, workspaces learning progress, and ticket
  worklog gates; suggest next /dev-workflow:* command.
argument-hint: "<Ticket ID?> Leave empty for domain-knowledge only; with ticket also show gate progress and next subcommand"
arguments: [ticket_id]
disable-model-invocation: false
---

# /dev-workflow:status

Apply `references/skill-quality.md`; status is read-only and separates structural, semantic, and human-final state.

Apply `references/locale.md` (auto-detect and record `Chat locale` on first workspace command).

Show concise knowledge and gate progress.
Read `references/workflow.md`, `references/project-root.md`, `references/locale.md`, `references/workspace-health.md`.
Reply in user language.
Without ticket: report domain freshness (see `bin/check-workspace.sh` W0–W6 checks — plugin dir,
PROJECT.md, domain-knowledge/INDEX.md, worklogs/ layout, stray files, per-ticket INDEX.md,
marker-slug consistency) + run its summary directly, do not re-derive by hand. Also list any
`domain-knowledge/coaching-tickets/*.md` with `Status: OPEN` (id + title) and any active
`epic-map/*.md` progress so the user sees async items waiting. With ticket: report gate state from
**that** worklog INDEX only (`task-isolation.md`) plus pending `mini-tasks/*.md` count if present,
and the loop cost from `bin/experience-log.sh summary --ticket <Ticket>` (`fix_loop` / `gate_fail` /
`review_fix` counts — a ticket with 3+ is stuck; say so and suggest the upstream stage to revisit); lead with
the phase group from `references/workflow.md` "Phase grouping" (Spec-locked/Built/Verified/Shipped),
individual gate letters second — e.g. `Verified (G7 PASS, G8 FAIL)`, not a bare gate-letter dump.
Suggest `:clean` if G9 PASS and user wants to free memory — `:clean` only needs G9, not `:audit`.
No code changes; keep default output short.
Report G9 structural, AUDIT semantic, and human sign-off separately. Run the checker when possible;
never infer PASS from a checkbox alone. Include uncertainty and exactly one next command.

**Audit-pending nudge.** Without a ticket, read the `INFO W7 — audit-pending` line from
`bin/check-workspace.sh` directly (do not compute days by hand) and surface it as a one-line list
when present — e.g. `3 ticket(s) shipped, not yet audited: TICKET-42 (6d), TICKET-51 (1d), adhoc-foo (14d)`.

**Harness² telemetry nudge.** Without a ticket, run `bin/experience-log.sh summary --min-tickets 2`
when an experience log exists; if recurring patterns appear, surface a one-line hint to run
`/dev-workflow:evolve`.
This is a visibility nudge only — never blocks, never auto-runs `:audit`, never changes any gate.
It exists because `:audit` is the one gate with no structural enforcement (`references/risk.md`'s
own timebox table already flags it as the gate most likely to get cut under deadline pressure) —
`:status` is the cheapest place to keep it visible without adding ceremony to `:ship`.

Calling this mid-pipeline (after some gates PASS, before the ticket is done) is a legitimate,
low-cost way to re-orient — not just a start/end check. `check-gates.sh --json` gives a full
G0–current PASS/FAIL snapshot plus the exact next command to copy-paste in one call, cheaper than
re-deriving gate state by hand from memory of what ran earlier in the conversation.
