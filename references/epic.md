# Epic mode

Read only when `risk.md` routing row 0 matches (`skills/start/SKILL.md`). This file owns the epic
split, the dependency map and the one split confirm; it never runs a child's `:spec`/`:clarify`
itself before that confirm. Enter it without asking whether to split — say so in one line.

No child worklog opens before the split confirm. A split is flat: if a child looks like it needs
splitting again, say so (multi-level epics are unvalidated).

## The signal numbers

**These two numbers (4, 2) are an unvalidated starting guess, not a measured
threshold.** No pilot run has logged real claim-count/Type-count data against
split-vs-no-split outcomes yet (`templates/pilot-metrics.md` is still
empty in every workspace checked). If a pilot log accumulates enough rows to
show these numbers firing too early (splitting tickets that shipped fine as
one) or too late (a ticket that should have been split wasn't), adjust the
numbers here from that evidence — not from a new guess.

## Steps

1. **Read the whole request before splitting anything.** Do not start
   proposing child tickets from the first paragraph — read the full
   description/brief, and skim `domain-knowledge/` for constraints that bound
   how it can be split (existing module boundaries, service ownership).

2. **One analysis pass, not incremental discovery.** Per
   `references/skill-quality.md` "Plan-first discipline" — enumerate the full
   scope in one pass. For every natural sub-part, work out now, not later:
   - Proposed child ticket name + one-line scope. If the epic itself came in
     without a real tracker ID, derive each child's name as an `adhoc-<slug>`
     per `references/task-isolation.md` "No Ticket ID given" (2–5 words,
     kebab-case, drawn from that child's own subject) — same convention a
     bare `:start`/`:spec` call would use, so each child's worklog folder is
     unambiguous the moment `:spec`/`:start` opens it. If the user later
     supplies real tracker IDs for one or more children, rename those
     folders per that same section instead of keeping the adhoc name.
   - `Type:` per `references/ba-integrity.md` (Bug / New feature / Spec
     change / Requirement change) — a mixed epic almost always produces
     children of different Types; do not force one Type onto all of them.
   - `Risk:` first guess per `references/risk.md` (money/authz/PII/legacy →
     P0; user-visible behavior/API → P1; else P2). This is a starting
     estimate — `:spec` on each child still sets the real Risk from its own
     investigation; do not treat this as final.
   - **Dependency & parallelism**: record `blocks` / `blocked by` edges and partition independent unblocked children/mini-tasks into **Waves** (`Wave 1, Wave 2…`, `parallel-safe`), placing shared schemas/migrations/APIs/types in **Wave 1** (Contract-first) and consumers in Wave 2+. Validate `epic-map.md` with `bin/mini-task.sh dag-check` so zero cycles or Wave inversions slip through.
   - **Shared contract freeze & context pack**: lock shared API payloads, DB schemas, events/enums, and `file:line-range` maps in `epic-map.md` + project-level `epic-map/shared-context-<epic>.md` (`bin/mini-task.sh init <epic-slug> --project <slug> --project-only`) once before Wave 1 opens any child worklogs. For multi-service or cross-module epics, reserve a final-Wave integration/E2E contract child to verify cross-child composition.
   - **Model tier estimate**: assign each child/unit a starter cost tier via `bin/mini-task.sh route` (`T1-LITE` / `T2-STD` / `T3-PRO`).
   - **Concrete risk or difficulty** you can already see from this read alone
     — a migration with no obvious rollback, a consumer you're not sure
     exists, a shared table two children both touch. Write it down now even
     if unconfirmed; this is exactly what the whole pass exists to surface
     before anyone opens an editor.

3. **Run the multi-angle BA pass once, across the whole epic** (per
   `references/ba-integrity.md` "Multi-angle BA pass") — user-facing,
   data/state, consumer angles — but at the epic level: what does the
   business need confirmed before *any* child can safely start, not
   per-child trivia. This is the one place this stage is allowed to ask
   business questions directly, instead of deferring them to each child's own
   `:clarify` — the entire point is that the user answers epic-shaping
   questions **once**, before ten children each ask a smaller version of the
   same thing.

4. **Present one summary, not a form:**
   - A short table: child ticket, Type, Risk (estimate), depends-on.
   - A short numbered list of open questions that decide *how the epic is
     split* or *whether a child is even needed* — not implementation
     questions (those stay with each child's own `:clarify`). Example of the
     right altitude: "Trả phí theo tenant hay theo user trong tenant?" (shapes
     which children exist). Wrong altitude: "nút Save màu gì?" (belongs to a
     child's own `:spec`).
   - State plainly which children are P0/P1 (hard lane, full G0–G9+AUDIT,
     no shortcuts) versus P2 candidates — so the user isn't surprised later
     by how heavy a given child turns out to be.

5. **Wait for one confirm covering the whole split** — free-text reply is
   fine, matched the same way `:clarify`'s "Ask once" step matches answers:
   echo the match back before writing anything. This confirm authorizes the
   *split and question answers*; it is not a `CONFIRM G3:` phrase and does
   not substitute for any child's own G3 — each child still gets its own
   human confirm at its own Risk tier (`references/risk.md`; P0 children still
   need dual CONFIRM, no batching across children for P0).

6. **Write `epic-map.md` at the project level**, not inside any one ticket's
   worklog (`~/.workspaces/<project-slug>/epic-map/<epic-slug>.md` — sibling
   to `worklogs/`, per `references/project-root.md`'s layout, so it isn't
   mistaken for one ticket's artifact and isn't deleted by `:clean <ticket>`).
   Contents: child ticket table (name, Type, Risk estimate, depends-on,
   status — updates as children progress), the epic-level questions and their
   answers with `Source: user-message`, and the split rationale.
   Add an **ownership matrix** (`| Table / route / queue / event | Owning child | Readers |`):
   exactly one child owns each DB table's migrations, each route, each queue/event schema; two
   owners for one row is a split defect to fix before any child starts. Wave 1 ends with a
   **contract-freeze check** — a recorded command (typecheck, schema/OpenAPI validation, migration
   `up` → `down` → `up`) that must exit 0 before any Wave 2 child opens a worklog.

7. **Cross-check the dependency graph with a duplicate-scan before handing
   off**, once `blocks`/`blocked by` edges from step 2 are on paper — apply
   `references/ba-integrity.md`'s duplicate-scan across the *whole child
   list*, not one ticket at a time: for every child A that writes a
   field/contract another child B is recorded as depending on, actually
   search whether B (or any other child not yet listed as depending on A)
   also reads/encodes that same field/contract elsewhere. This catches an
   edge the epic-level read missed, not just confirms the edges already
   written down. Record any edge this finds as a **draft** addition to the
   table (`Source: duplicate-scan, unconfirmed`) — do not silently add it as
   fact. A human still reviews the full graph before the first child starts;
   this step narrows that review to confirming/rejecting scan-found edges
   instead of finding them from a blank page.

   **If the scan adds any draft edge, stop and get it confirmed or rejected before any child starts.**

8. **Run the children — automatic after the one confirm.** The split stop (step 5) also offers:
   **continue in order** (default), **fan out Wave 1**, or **stop after `epic-map.md`** (split only).
   - Continue: run the first unblocked child through the single-ticket flow in `skills/start/SKILL.md`.
     When its final stop is cleared, update `epic-map.md`, take the next unblocked child and go on.
     No unblocked child left while some are incomplete → report the block; never call the epic done.
   - Fan out (`>= 2` independent `parallel-safe` children in Wave 1, `references/parallel-dispatch.md`):
     compile project-level `shared-context` once, spawn wave workers with host model tiering
     (`bin/mini-task.sh route`, isolated worktrees when touching overlapping dirs), require every child
     to complete full Valid/Invalid/Edge/Security TDD + checklist + **independent Peer Review
     (`--stage mini-review`)** (`bin/mini-task.sh verify`), and merge Shared Blackboard discoveries
     before Wave 2.
   - Each child keeps its own gates, `CONFIRM G3:` (never batched across children), AUDIT and P0
     dual confirm.

## What epic mode does not do

- Does not edit product code directly, lower any child's Risk lane (`references/risk.md`), or let parallel subagents share unisolated edits or skip per-child RED→GREEN evidence + checklist.
- Does not replace `:audit`. Individually audited children still require cross-child composition verification when interfaces span services.

## Result rules

- Any epic-level question left unanswered → do not write `epic-map.md` as
  final; keep it `Status: DRAFT` and re-ask only the remainder.
- Never invent a child's Risk/Type as final — mark it `estimate, confirmed at
  :spec` so nobody downstream treats this stage's guess as G1's real answer.
- Never silently merge two children back into one to save a round of
  questions — if splitting turns out to add pure ceremony for children with
  no real dependency or shared risk, say so and offer to merge them back
  *before* writing the map, not after.
