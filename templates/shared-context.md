# Shared Context Pack: [Ticket_ID]

Compile ONCE by Coordinator before dispatching workers (`<= 120` lines). Workers read this instead of re-scanning repos.

## Invariants (NEVER break across any task or mini-task)
- **Rules & Scope:** Edit `Owned files` only; zero unrequested refactors or gate changes.
- **Flow & State:** Preserve state transitions, auth/permissions, and caller signatures (`…`).
- **Logic & Features:** Keep existing sibling features intact; cover happy + error + edge cases (`…`).
- **UI / UX:** Preserve layout tokens, copy, loading/empty/error states, and a11y (`…` or `N/A`).

## Frozen contracts (types / API payloads / schemas / error shapes)
- Contract 1: `…`

## Target map (exact files + line ranges)
- `MT-001` (`Wave 1`, `T2-STD`): `path/to/fileA.ext#L10-L85` — scope: …

## Verified commands (from `PROJECT.md` / runner discovery)
- **Single-test template:** `…`
- **Regression suite:** `…`
- **Typecheck / Lint / Build:** `…`

## Reused helpers (extend — do not duplicate)
- `helperName(args)` at `path/to/helper.ext#L1-L40` — behavior summary

## Active Wave Peers (for live `send_message` coordination)
<!-- Registered via `bin/mini-task.sh peers`; format: Wave N | MT-ID | agent_id | role | Owned files -->

## Shared blackboard (appended across waves by `bin/mini-task.sh merge`)
<!-- Workers emit 1-line `Shared discovery:` only; Coordinator dedups here for downstream waves -->
