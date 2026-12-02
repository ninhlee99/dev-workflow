# 04 Plan: [Feature_Name]

- **Input:** `02-spec.md` + `03-clarify-report.md`

## Standard DoD (per task)

Task is ☐ Done only when:

1. Code + tests match the DoD column across **all 4 axes** (Valid happy path + Invalid/error cases + Boundary/Edge cases + Security/authz/injection checks)
2. Maps to at least 1 AC or claim
3. Test command is explicit (repo)

## Environment preflight (before :build)

| Prerequisite (PROJECT.md) | Check command | Exit |
|---|---|---|
| DB / Docker / `.env` keys / seeds | `…` + one targeted test | ☐ 0 ☐ FAIL — fix first |

## Tasks

| # | Wave | Task | AC / claim | Depends on | Model tier | Owned files | DoD / test command | Command discovery proof | Status |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | | AC-01 / C-01 | — | T2-STD | `…` | `…` (valid+invalid+edge+security) | runner/path unverified: … | ☐ |
| 2 | 1 | | | | | | | | ☐ |

## Regression matrix (touched modules)

| Legacy module / flow | Repo | Test command | In plan? |
|---|---|---|---|
| | | | ☐ |

## Reuse & early migration check

- **Existing helpers / components reused:** … (checked before writing new code)
- **Migration / backward-compat note:** … (expand-contract / non-locking index, or N/A — no schema change)

## Rollback & blast radius (required if migration or feature flag)

- **What breaks if this is wrong:** …
- **Undo path:** migration `down` / flag off / revert commit — or N/A (no migration, no flag)

## Final verification commands (run before closing G6/G8)

| Check | Command | Required? |
|---|---|---|
| Wave-1 contract gate (typecheck / schema / migration up-down-up) | `…` | ☐ Yes ☐ N/A (single Wave) |
| Regression suite | `…` | ☐ Yes ☐ N/A |
| Typecheck / Build | `…` | ☐ Yes ☐ N/A |
| Lint | `…` | ☐ Yes ☐ N/A |

## Risks (from clarify report)

- …

## Slice order

1. …

## Coverage gap (before Build — print)

| AC / claim | Has task? | Note |
|---|---|---|
| AC-01 | ☐ | |
