---
name: test
description: >-
  Run tests; record machine evidence. Under --strict/P0, checker verifies
  SHA vs git HEAD and junit file contents.
argument-hint: "<Ticket ID> Run after review — fill 06b-test-evidence.md"
arguments: [ticket_id]
disable-model-invocation: false
---

# /dev-workflow:test

Apply `references/skill-quality.md`; filenames and logs count only when tied to executed assertions.

Apply `references/locale.md` (auto-detect and record `Chat locale` on first workspace command).

1. Refuse if `06-review-qa.md` still has P0/P1 Status=`OPEN` — run `/dev-workflow:fix` first. Never patch production code inside `:test`; if a test fails, stop and route to `:fix` or `:build`.
2. Commit any remaining changes (including `:fix` work that `:review` has re-verified) cleanly — under `--strict`, dirty files fail SHA verification — then sync **Commit SHA** in `05-impl-log.md` to `git rev-parse HEAD` and fill `06b-test-evidence.md` (output + SHA + CI URL or junit path).
3. Run `bin/diff-hygiene.sh` + static checks (`typecheck` / `lint` / `build`) + security/dependency/secret check (if configured in repo, e.g. `npm audit`, `brakeman`, `gitleaks`, or diff secret scan) + regression suite + AC tests covering **Valid**, **Invalid/Error**, **Boundary/Edge**, and **Security** cases (`injection`, `authz`, `input bounds`, `leak`), logging every executed command with `Exit = 0`.
   **Production parity:** the ledger must include the production build/bundle (`build`, SSR/bundler
   errors only appear there) and `typecheck`; with a DB migration, also migration `up` → `down` →
   `up` on the test DB. Record each in `## Production parity`.
4. If `Touches UI = Yes`: run any E2E/browser suite configured in `PROJECT.md` / repo (mandatory when present) or a headless smoke check (Playwright / `webapp-evidence` / `orca` browser) verifying the `QA handoff` oracles at **1280px and 375px**: Happy + error state, `console.error` = 0, uncaught `pageerror` = 0, unexpected network ≥ 400 = 0, plus a **negative auth check** (signed-out and wrong-role user opening the URL directly). Record screenshot/recording paths in `## Screenshots / recordings`.
5. Prefer real junit/xml path (non-empty, `tests > 0`) so `--strict` can parse failures=0.
6. Run `/dev-workflow:check <Ticket> [slug] G8` (add `--strict` before merge path).
7. Zero failing tests required across all ledger rows.

## Non-strict vs `--strict` — what actually changes

Non-strict (default): checker verifies the evidence file's *shape* — SHA present and
plausible-looking, a CI URL or junit path filled in, no failing-suite row. It does not open the
junit file or check the SHA against git.

`--strict` (required before merge): checker actually opens the junit/log file and searches for
`failures="[1-9]` / `<error`, and confirms the Commit SHA matches `git rev-parse HEAD` in this
repo right now. A stale SHA (yesterday's commit, evidence pasted from a different branch) passes
non-strict and fails `--strict` — that gap is the whole point of running `--strict` before merge
instead of trusting the non-strict pass from earlier in the loop.

Run non-strict while iterating; always run `--min G9 --strict` for P0/P1 as the actual pre-merge gate (use `--min G9` for P2/Refactor when optional upstream gates were skipped).

## 9/10 controls

Add an executed-command ledger for every distinct command in `04-plan.md` and every PASS command in
`05-impl-log.md`: command, cwd, start/end, exit code, artifact, and covered IDs. Missing commands fail
G8 unless a confirmed supersession names the replacement. Require assertion-level evidence per AC;
suite totals alone do not prove intended behavior.
