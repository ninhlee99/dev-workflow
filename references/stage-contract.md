# Stage contract — single source of workflow truth

This table is authoritative for prerequisites, owned output, blocking conditions, and routing.
Skill descriptions, command tooltips, templates, checker, README, and USER-GUIDE must not contradict
it. Update this file first, then run `tests/regression.sh` to detect contract drift.

`Requires` marked **(preferred)** means the stage runs standalone and self-analyzes the ticket
directly when that artifact is absent — it does not hard-block. Everything else in `Requires` is a
genuine blocker. Worklog artifact filenames renamed with the stage: `03-clarify-report.md`
(formerly `03-conflict-*`); static clarify process rules live at `references/clarify-readme.md`.

| Stage | Requires | Owns/produces | Blocks on | Next |
|---|---|---|---|---|
| decompose | epic-shaped request (spans >1 service/repo, mixes ticket Type, or independently shippable parts) | `epic-map.md` (project-level): child tickets + Type/Risk estimate + shared contract freeze + dependencies (`parallel-safe` tags) + epic-level Q&A, one confirm; cross-checked with duplicate-scan | any epic-level question unanswered | first unblocked child's spec/start |
| learning | locale (auto-detected) + project brief/path | domain knowledge with provenance + `Verified commands` cheat sheet in `PROJECT.md`; opens coaching ticket per unclear function purpose | unknown structural/nav facts | coaching (async, per ticket) or spec |
| coaching | existing knowledge + (explicit user correction, post-fix domain trap, or coaching ticket answer) | before/after delta, impacted consumers (specs/tests/config/copy/persisted data/jobs/flags), changelog; self-closes non-conflicting Path A | unconfirmed delta/impact | spec or clarify |
| spec (G1) | G0 + ticket input | Type, Risk, AC/NEG/PERM/EDGE, non-functional/concurrency check, UI or API contract oracle | missing type/risk/source; ambiguous requirement | clarify (self-chained) |
| clarify (G2/G5) | G1 + Type (preferred — self-classifies if absent) | type-specific evidence map (with executable probe for Bug when helpful), claims, Q&A | NO/UNCLEAR without decision | confirm |
| confirm (G3) | G2/G5 decisions visible | exact human phrase/provenance (P1/P2 may combine with `:start` Step 2 agreement + show-back) | missing/unauthorized/ambiguous decision | plan |
| plan (G4) | G3 (preferred — self-analyzes ticket if absent) | runnable task/DoD/test mapping + reuse-first check + early migration safety + final verification commands | uncovered AC/claim; unresolvable command | build |
| build (G6) | G5 (preferred — calls plan, which self-analyzes, if absent) | per-task RED→GREEN evidence, code, diff hygiene, static checks + regression, coverage map, SHA | red test for wrong reason; scope drift; uncovered id | review |
| review (G7) | G6 + actual diff | independent diff/migration/frontend/test-quality findings (isolated subagent preferred) + AC/side-effect evidence | no diff; OPEN P0/P1; missing evidence | fix or test |
| fix | OPEN findings | triage decision + narrow change + regression/static proof + recurring-trap coaching prompt | unjustified decision; unresolved P0/P1 | review |
| test (G8) | G7 | executed-command ledger (tests + static checks + regression) + UI browser/smoke check + raw/JUnit + clean SHA | planned/static command not run; failure; stale/dirty SHA | check |
| check | requested minimum gate | deterministic PASS/FAIL/JSON result | any structural/provenance failure | owning stage |
| ship (G9) | G8 | deployment-profile safety/rollback plan (with lightweight presets for library/docs/internal tools) | unsafe migration/rollout/rollback/ownership | audit |
| audit (AUDIT) | G9 strict | C1–C8 quotes, verdicts, reasoning (isolated subagent preferred), human sign-off (`AUDIT CONFIRM:`) | any missing/UNCLEAR/INCOHERENT pair | owning stage |
| status | workspace/ticket selector | read-only state, uncertainty, one next action | ambiguous selector/path | user clarification |
| clean | exact ticket + G9/Trivial or explicit force | archive receipt or confirmed purge receipt (+ pilot-metrics nudge if `Pilot: yes`) | broad target; unconfirmed purge | start/status |
| start | ticket + resolvable workspace | single deep-analysis pass (with Bug probe), collapsed P1 confirm, closed verify loop (`build → isolated review → fix? → test → check`), P1 pre-drafted ship+audit for one final sign-off | epic-shaped or >4 claims/>2 Types (routes to decompose); G0 fail (missing knowledge: consented fast learning bootstrap, else stop; stale/contradicted: coaching); unresolved P0/P1/clarify; P0 ship/audit manual | owning stage at the stop point, or ship/audit |

## Ticket-type strategy dispatch

| Type | Required investigation |
|---|---|
| Bug | Reproduce → real execution path → root cause → sibling path only when same mechanism is evidenced |
| New feature | Closest analog → insertion points → constraints/contracts → negative integration effects |
| Spec change | Exact before/after → every consumer of changed behavior → signed side effects |
| Requirement change | Exact old/new rule → every encoding across code/config/copy/docs/repos → named authority |
| Refactor | State the no-behavior-change claim → confirm existing test coverage → duplicate-scan → route straight to `:build`, skipping spec/clarify (not for P0, which runs every gate) |

Mixed tickets use claim-level Type. They must not use one strategy for all claims. A ticket mixing
Refactor with any other type is not a Refactor — the moment a claim changes observable behavior it
moves to its real type.

## Entry-point stages (outside the gate sequence)

`decompose` and `start` do not own a gate themselves (no `G0`…`G9`/`AUDIT`
row belongs to either) — they own **sequencing and stop-point count**, not
verdicts. Every gate they pass through still runs the owning stage's real
requirements from the table above; `check-gates.sh` does not know either
stage exists and does not need to. `decompose` runs before any child's
`spec`/`start`. `start` is the default way to walk `spec`→`check` (and hand
off to `ship`/`audit`) with as few user-visible stops as the ticket's Risk
allows — never a shortcut around what a stage requires. Calling a named
`/dev-workflow:<stage>` command directly instead of `start` remains valid for
manual, step-by-step control of one specific step. `references/risk.md`'s
P0/P1/P2 lanes govern `start`'s stop count exactly as they govern the manual
path; `start` does not introduce a fourth lane.

`evolve` and `feedback` run outside ticket gates (`references/harness2.md`): `evolve` aggregates
`bin/experience-log.sh` telemetry across tickets, drafts targeted project or
plugin improvements, validates with `bin/evolve-eval.sh`, and requires human
`EVOLVE CONFIRM:` before mutating core plugin skills/rules/scripts; `feedback`
dedupes user-reported plugin issues and files them via `gh`.
