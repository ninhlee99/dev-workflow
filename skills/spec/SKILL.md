---
name: spec
description: >-
  Normalize Intent + Spec; set Risk P0/P1/P2. P0 must add 02b-security.md.
  If Touches UI: fill QA handoff oracle table so independent QA can design
  test cases from this spec alone.
argument-hint: "[Ticket ID] [ticket URL] [requirements path or paste] — Ticket ID optional, derived if omitted and a worklog is needed"
arguments: [ticket_id, url_or_path, spec_path]
disable-model-invocation: false
---

# /dev-workflow:spec

Apply `references/skill-quality.md` and the authoritative `references/stage-contract.md`.

Apply `references/locale.md` (auto-detect and record `Chat locale` on first workspace command).

No Ticket ID given → follow `references/task-isolation.md` "No Ticket ID given": proceed with
this stage normally; only derive an `adhoc-<slug>` worklog name once a decision actually needs
persisting, not before.

You are the BA on this ticket, not a transcriber. Read `references/ba-integrity.md` before
normalizing — it governs how skeptically you treat "current code behavior" as ground truth, how
you adapt that skepticism to this project's risk profile, and what you're actively looking for
(old-spec-vs-new-spec conflicts, documented-vs-actual mismatches, a fix that only patches the
loud symptom). Apply it now, not just when something already looks broken.

**First, classify the ticket** — Bug / New feature / Spec change / Requirement change / Refactor —
per `references/ba-integrity.md`'s "Classify the ticket first" section, and record it as `Type: …`
in **both** `01-intent.md` and the worklog `INDEX.md` (`Type:` field, next to `Risk:`) —
`INDEX.md` is what downstream stages (`:clarify` especially) actually check, so a classification
that only lives in `01-intent.md` will get missed. Each type has its own investigation strategy in
that file; use the matching one, not the bug procedure by default. A ticket mixing types → split
into separate claims per type rather than forcing one strategy over both.

**Type: Refactor short-circuits this stage's content, not its artifacts** (not for P0: money, authz,
PII, legacy data or irreversible migration runs every stage, `references/risk.md`; set Risk first). Per
`references/ba-integrity.md`'s "Refactor" section, state the no-behavior-change claim and confirm
test coverage in `01-intent.md`. Still write `02-spec.md` (G1 checks for it) with `Type: Refactor`
selected, Risk set per `references/risk.md`, and the no-behavior-change claim + coverage
confirmation in place of Scenario AC/NEG/PERM/EDGE — there is no new AC to normalize, so the AC
section states that plainly instead of being left blank. Then hand off straight to `:build`,
skipping `:clarify`/`:confirm` (stage-contract.md's entry-point routing) — no spec delta exists
for `:clarify` to diff. If any claim in the ticket isn't provably behavior-preserving, that claim
is not Refactor — reclassify it and run this stage's full process for it.

Normalize requirements into worklog. Attach a source/truth label to each decision-driving
requirement. Reporter wording is `DOCUMENTED`, not independently verified, unless corroborated;
analyst inference remains `INFERRED`.
Set **Risk** per `references/risk.md` and header flags (`Touches UI?`, `Touches DB/Schema?`, `Breaking API?`).
Use `bin/worklog-init.sh <Ticket_ID> --type ... --risk ... --ui ...` to initialize missing worklog files fast.
If `Touches DB/Schema = Yes` or `Breaking API = Yes`, fill in `## Non-functional & API contract oracle`
before `:plan`: expand-contract / zero-downtime constraints (old-code compat, lock-free index, batch
backfill), **legacy rows** (how existing rows with `NULL`/old enum values behave after the change)
and **cache / search-index invalidation** (which keys or indexes must be purged or reindexed).
APIs, webhooks, and jobs need a **concrete contract example** — one real payload or type, the
idempotency key, and the timeout/retry policy — not a prose description.
If P0: create `02b-security.md` from template and tick its built-in OWASP baseline
(`references/security.md`) — that baseline is the required bar on every machine. An external
`security-review` skill, if installed, is extra coverage only; fold its findings into `02b-security.md`.
Fill Scenario AC + NEG/PERM/EDGE (+ UI if needed). When touching APIs, webhooks, background
jobs, or state transitions (`Touches UI = No` or full-stack), fill `## Non-functional & API contract
oracle` (status code, response/event schema, idempotency/double-submit, pagination/timeout bounds,
and observability/PII-audit constraints) or mark N/A.

If Touches UI = Yes: fill `## UI states` (including double-submit/optimistic rollback, mobile/responsive,
and keyboard/a11y focus) and the **QA handoff — testable oracle** table in `02-spec.md`. This
worklog does not run QA itself — that happens later, outside this pipeline, by a human tester or
a tool like `qa-intelligence`. Its only job here is to make sure whoever does QA next can design
test cases **from this file alone**, without asking the dev what a field is called or what
"success" looks like on screen. "Shows success message" is not a testable oracle; name the real
field/button label and the exact machine-checkable signal (`expected_text`,
`expected_url_includes`, `expected_result_count`, `expected_network`, or `other` with a precise
description). Screen not designed yet → mark the row `☐ TBD — confirm before :build closes`,
never leave it silently blank.

Empty knowledge → `:learning`; wrong/changed → `:coaching`.
Before PASS, verify exactly one Type per claim, exactly one Risk, every requirement has a source or
explicit `UNVERIFIED`, and every UI oracle is observable without asking the implementer.

## Standalone use — self-chain into `:clarify`

`:spec` runs standalone with no other stage's output required. Once this stage's own PASS bar
above is met, check whether any claim is ambiguous or contradicts observed running behavior. If
so, say so before continuing — e.g. `"N claim(s) need clarification — running :clarify now. Say
'stop' to hold here instead."` — then **invoke `:clarify` yourself**, so a bare
`/dev-workflow:spec <Ticket>` call leaves the ticket with both a normalized spec and its open
questions surfaced/decided, not just a spec that silently defers questions to a stage the user may
never call. This is a heads-up, not a blocking question — proceed unless the user's next message
says to stop. Skip this internal call when there is nothing ambiguous to raise — an empty claim
table doesn't need a `:clarify` run manufactured for it.
