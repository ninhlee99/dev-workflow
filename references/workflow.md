# Dev Workflow rules

Goal: clear requirements before code. Use `workspaces/<project-slug>/` from `project-root.md`.
Risk tiers: see `references/risk.md` (P0 hard / P1 hard / P2 fast).

## Output contract
- Read `references/locale.md`: **chat/setup in user language**; gate keywords stay English.
- Reply only the asked scope.
- Format: verdict → gaps → next command.
- Keep status short; ask max 3 numbered questions.
- Use `[LEARNING]` / `[COACHING]`; artifact **labels** English; notes may follow user language.
- Workspace: `references/workspace-health.md` + `bin/check-workspace.sh`.
- Per ticket isolation: `references/task-isolation.md` (no cross-worklog bleed).
- After ship: optional `:clean <Ticket>` → `bin/clean-worklog.sh` (archive/purge that worklog only).

## Gates and dispatch
| Gate | PASS means | FAIL command |
|---|---|---|
| G0 | domain knowledge matches ticket scope | empty → `:learning`; wrong/changed → `:coaching` (directly, or by answering a coaching ticket `:learning` opened — see `references/learning.md`/`coaching.md`). `:start` runs neither, except a consented bootstrap on missing knowledge — see "Stage order" below. |
| G1 | AC + Risk set; **P0 also `02b-security.md`**; **Touches UI also QA handoff oracle table** | `:spec` |
| G2 | each non-MATCH has decision, owner, date (P2 soft unless `--strict`) | `:clarify` |
| G3 | human `CONFIRM G3:` on INDEX **and** `03b-human-confirm.md` (no AI names; P0 + PM); P2 soft unless `--strict` | `:confirm` |
| G4 | tasks map to AC/claims (P2 soft unless `--strict`) | `:plan` |
| G5 | no OPEN Qs (P2 soft unless `--strict`) | `:clarify` |
| G6 | coverage map + tests pass | `:build` |
| G7 | AC evidence How/By + no OPEN P0/P1 review findings (P2 soft unless `--strict`) | `:review` (then `:fix` if findings) |
| G8 | test evidence + machine fields; `--strict`/P0 = CI-native verify | `:test` |
| G9 | ship safety + canary/soak/on-call/SLO + rollback | `:ship` |
| — | semantic audit: worklog claims agree with each other (post-structural, not encoded in check-gates.sh) | `:audit` |

WAIVE only on INDEX: `Gate/claim | reason | owner | expiry | PM note`.  
P0: no WAIVE G3/G8. `--strict` or P0/P1: machine evidence required. `--strict`: no G8 WAIVE.

## Phase grouping (for status/user-facing reports only)

11 gate names (G0–G9 + AUDIT) is too many to hold in memory command-to-command. `check-gates.sh`
and every stage's own PASS/FAIL keep the exact gate names — this grouping changes nothing about
what's verified, only how `:status` and `:start` summarize it to a human:

| Phase | Gates | Means |
|---|---|---|
| **Spec-locked** | G0–G3 | scope understood, decisions made, human signed off |
| **Built** | G4–G6 | planned, implemented, tests pass |
| **Verified** | G7–G8 | reviewed, tested with evidence |
| **Shipped** | G9 + AUDIT | deployed safely, semantically coherent |

Report the phase first (`Verified (G7 PASS, G8 FAIL)`), the individual gate letters second — never
the reverse. Anyone who wants the exact gate still gets it in the same line; nobody has to look up
what "G6" means to understand overall progress.

`check-gates.sh` verifies structure only (field present, not a repeated placeholder, SHA matches
HEAD). It cannot verify a Rollback plan actually undoes the Migration described two sections above
it — that needs a reader, not a regex. `:audit` is the required semantic layer on top; G9
structural PASS is necessary but not sufficient for ship to be final. See `references/audit.md`.

## Stage order

`:learning`/`:coaching` are independent of the delivery pipeline below; `:start` dispatches
neither (one exception, below) — the user runs them directly. `:learning`'s unclear findings become async coaching
tickets in `domain-knowledge/coaching-tickets/`, answered one at a time via
`:coaching <ticket-id> <answer>` whenever the user gets to them — this loop runs on its own
schedule, entirely outside `:start`.

`:start` runs one analysis pass (including read-only repro probes for `Bug` when needed), then
dispatches continuously through the delivery pipeline **only** — never past it. If G0 fails because
domain knowledge is **missing** (fresh repo), `:start` asks once to run a fast `:learning` bootstrap
and continues only on a yes. If knowledge is stale or contradicted, it stops and tells the user to
run `:coaching`, then `:start` again; it never runs `:coaching` for them.
Delivery then follows `:spec` → `:clarify` → `:confirm` → `:plan` → `:build` →
(isolated `:review` → `:fix` loop, max 2 auto-passes) → `:test` → `/dev-workflow:check` →
`:ship` / `:audit` (P1: pre-drafted via isolated `:audit` subagent for one combined final sign-off;
P0: always separate manual stops) → `:status` → (`:clean` when ticket done), stopping early only
at a genuine blocker. See `skills/start/SKILL.md` and `references/stage-contract.md`.

Lifecycle guardrails (`hooks.json` + `rules/AGENTS.md`) reinforce commit/push checks and dirty-build
stops automatically; large tasks shard into parallel Waves of atomic mini-tasks via
`references/parallel-dispatch.md` + `bin/mini-task.sh` (`shared-context.md` compile-once memory +
`references/model-routing.md` cost-optimal tiering); `:fix` and `:audit` feed recurring domain
traps back into `:coaching`, and record Harness² telemetry via `bin/experience-log.sh`
(`DEV_WORKFLOW_TELEMETRY=1`) so `/dev-workflow:evolve` can promote cross-ticket fixes safely
(`references/harness2.md`).

If current stage already PASS, jump to next. End `:spec`, end `:plan`, and before close `:build`: print uncovered AC/claim map; any gap = FAIL.
P2 fast lane may WAIVE G2/G3/G4/G5/G7 with INDEX rows — never silent skip.

## Independence

Each stage above is independently runnable, not just chainable through `:start`. `:spec` self-chains
into `:clarify` for any ambiguous claim; `:plan` self-analyzes the ticket when spec/clarify weren't
run; `:build` calls `:plan` (which self-analyzes if needed) when no plan exists yet. A result built
this way is marked `Source: self-analyzed (no upstream artifact)` so later stages and humans can see
it wasn't built from confirmed scope. `:confirm` and `:audit` are the exception — their human
sign-off requirement is never satisfied by self-analysis. See `references/stage-contract.md`'s
**(preferred)** markers for exactly which `Requires` entries soften this way.

## Entry points: `:start` and `:decompose`

`:start` (and the bare `/dev-workflow` alias) is the default way to run a single ticket
start-to-`:check` — same gates, same evidence bar as calling every `/dev-workflow:<stage>` command
by hand, just fewer stops: one deep analysis pass up front, one collapsed confirm, then continuous
dispatch until a genuine stop (P0/P1 finding, an upstream OPEN clarify claim, or `:ship`/`:audit`,
which stay manual on purpose). The named `/dev-workflow:<stage>` commands remain the manual,
step-by-step path for controlling one specific step — `:start` does not replace them, and either is
a valid way to work a ticket. See `skills/start/SKILL.md`.

`:decompose` runs *before* `:start` when a request is epic-shaped — spans more than one
service/repo, mixes ticket Type, or has independently shippable parts. `:start` also offers it
early, before its own single stop, when a ticket resolves to >4 claims or >2 Types without ever
spanning a second repo — same offer, just triggered by claim count instead of repo count.
`:decompose` never opens a child's worklog itself; it produces `epic-map.md` (project-level, not
inside any one ticket's worklog), cross-checks the dependency graph with a duplicate-scan before
hand-off, and hands off the first unblocked child to `:spec` or `:start`. See
`skills/decompose/SKILL.md`.
