# Per-Agent, Per-Task & Mini-Task Anti-Drift Guardrails

Hard operating rules preventing scope drift, broken business logic, regression, or UI/UX damage across solo and parallel multi-agent execution.

## 1. Five Non-Negotiable Task Invariants

Every task and atomic mini-task (`MT-xxx`) MUST preserve **all five** dimensions verified against `02-spec.md`, `03-clarify-report.md`, and `shared-context.md`:

| Pillar | Mandatory rule | Forbidden drift |
|---|---|---|
| **1. Rules & Scope** | Edit ONLY assigned `Owned files`; honor confirmed `PROJECT.md` / `domain-knowledge/` / `AGENTS.md` rules. | Drive-by edits outside `Owned files`, unrequested refactors, or editing/relaxing gate files. |
| **2. Flow & State** | Preserve caller signatures, API contracts, state-machine transitions, auth/permission guards, and DB invariants. | Skipping auth checks, altering return status/shape, or leaving orphaned intermediate states. |
| **3. Business Logic & 4-Axis Tests** | Satisfy 100% of `MT-ID` AC bullets; test ALL 4 axes: **Valid**, **Invalid/Error**, **Boundary/Edge** (`null`/empty/min/max/unicode/retry/race), and **Security** (injection/authz/IDOR/secret-leak/bounds). | Hardcoded stubs, happy-path-only code, swallowed errors, or skipping negative/edge/security cases. |
| **4. Features** | Run impacted tests on sibling flows and callers so existing features continue working unchanged. | Fixing one AC while breaking another endpoint, webhook, job, or consumer. |
| **5. UI / UX** *(or `N/A`)* | Match `QA handoff` oracles, loading/empty/error/disabled states, copy, tokens/spacing, responsiveness, and a11y (`aria`/keyboard). | Broken layout, missing error feedback, hardcoded placeholder copy, or desktop-only overlap. |

## 2. Role-Specific Agent Rules

- **Coordinator (`harness2` / `:start` / `:decompose`):**
  1. Never dispatch Wave `1` until `shared-context.md` freezes **Contracts** AND **Invariants (NEVER break)** across all 5 pillars.
  2. Never assign overlapping `Owned files` to two workers in the same Wave.
  3. Never accept a worker handoff without an **independent Peer Reviewer** `Review verdict: PASS` + `bin/mini-task.sh verify`.
- **Builder Agent (`agents/builder.md` / `:build` worker):**
  1. Read `shared-context.md` + assigned `Owned files` only — never guess hidden requirements; if blocked by contradiction or missing contract, **message Coordinator/owning peer via `send_message`** (STOP instead of inventing behavior).
  2. Write real behavior-proving RED test first, minimal code strictly inside `Owned files`, then GREEN + local lint/typecheck.
  3. Fill `Invariants preserved:` explicitly naming verified callers/flows/logic/UI checks, and respond directly to Peer Reviewer `send_message` findings before handoff.
- **Independent Peer Reviewer Agent (`agents/reviewer.md` / `--stage mini-review` / `:review`):**
  1. Must run in fresh context (read-only + test execution, no edit tools; never the builder; never accept builder chat reasoning as proof).
  2. Check **Requirement Fidelity** (every AC bullet implemented), **Regression Safety** (existing flows/callers intact), **5-Pillar Invariants**, **Test Authenticity** (non-tautological assertions), and `500`/`missing`/`injection`/`case`.
  3. Any `P0`/`P1`/invariant/UI/flow defect -> message owning Builder directly via `send_message` (`<= 5` lines with `path:line` + fix) for direct fix -> re-verify (max 2 passes, auto-escalate tier via `--retry 2`; escalate to Coordinator if still failing).
- **Auditor / Evolver (`:audit` / `:evolve`):**
  1. Never pass `INCOHERENT` pairs or missing human `CONFIRM` / `AUDIT CONFIRM` / `EVOLVE CONFIRM`.
  2. Only run `bin/evolve-eval.sh` PASS edits after explicit human sign-off.

## 3. Anti-Drift Stop Rule

If satisfying a task/mini-task requires **changing a frozen contract, weakening an AC, altering untouched module behavior, or breaking any of the 5 invariants**: **STOP IMMEDIATELY**, do **NOT** improvise or patch around the spec, and escalate to Coordinator (`:clarify` / `:spec` / user confirm).
