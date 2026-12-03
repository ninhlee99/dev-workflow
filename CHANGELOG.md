# Changelog

All notable changes to **dev-workflow** are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versions follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Added

- `bin/fix-scope.sh`: `:fix` checks its uncommitted delta stays inside the ticket.
- `check-workspace.sh` W8 warns on closed coaching tickets with no searched-files list.
- One closing block for standalone stages; under `:start` only the stop point prints it.

### Removed

- `/dev-workflow:decompose` → use `/dev-workflow`: epics are detected automatically and run from
  `references/epic.md`. `references/epic-signal.md` folded into the `risk.md` routing table.

### Changed

- Hooks act only in a session that invoked a dev-workflow skill doing ticket or code work (not
  `status`, `check`, `feedback`, `clean`, `learning`, `coaching`); the `Stop` reminder also needs an
  uncommitted file that session edited. Hosts that send no transcript behave as before.
- Routing is one table in `risk.md`; a non-P0 Refactor now goes straight to `:build` without an offer.
- Shorter skill/agent descriptions and SessionStart message; responsibility matrix moved to
  `references/responsibility.md`; the locale rule lives once in `skill-quality.md`.

### Fixed

- Plugin agents declare Claude Code tool names; the Antigravity bundle translates them at build time.
- `:spec`/`:start` state that the Refactor shortcut is not for P0.
- `:start` G0 bootstrap exception is now consistent across workflow and stage-contract docs.
- `:start` AUDIT sign-off shows the composed `AUDIT CONFIRM:` line back before writing it.
- `:build` no longer inherits the `tdd` skill's planning approval stop; `:ship` presets are a table.
- `tests/regression.sh` R30 no longer trips bash 3.2 brace expansion in its `sed` pattern.
- `hook-guard.sh`: scans what the same command is about to commit (`git add x && git commit`,
  `add -f`/`-u`/pathspec files, `xargs git add`, `git commit <path>`) for secrets and CONFIRM G3,
  including new files; an unfinished scan asks, leaves no process behind and stays inside the hook
  timeout.
- `mini-task.sh peers` no longer passes its entry to grep as options (duplicate entries);
  `diff-hygiene.sh` reads non-ASCII file names.
- `check-gates.sh`: only the `Touches UI?` line marks a UI ticket; a ticked `MATCH` claim no longer
  needs a Decision; JUnit skip detection counts testcases; the strict commit scan no longer flags
  `model.fit(` and uses `lib/secrets.sh`; bold/annotated `Sev` cells count as P0/P1.
- `hook-guard.sh`: sees git on later lines, in subshells, compound statements, after `cd dir &&` and escaped
  `&&`; ignores quoted multi-line text and non-shell heredoc bodies.
- `diff-hygiene.sh` exits 2 on an unresolvable diff instead of PASS.
- Existing project dirs keep their name (`My_App`); ticket IDs starting with `.` are rejected;
  `uninstall.sh`/`install.sh` leave a clone that lives inside a host dir alone;
  `mini-task.sh` reports a missing worklog; regression suite runs on bash 3.2.
- Escaped `\|` in a table cell no longer shifts columns (a P1 `OPEN` row could pass G7); real text
  starting with "test"/"foo" is not a placeholder; `hook-guard.sh` follows `eval`, `xargs`, `exec`,
  `env` flags and nested subshells, and skips parsing commands that never mention git.
- Secrets early in a large staged diff or commit are no longer missed (`pipefail` + `grep -q`);
  payloads over 100 KB use a coarse linear scan instead of timing out.
- Linux (`mawk`): the AUDIT gate no longer fails every coherence pair (awk `#{2,3}` did not match).
- From independent review: `install.sh --cursor` no longer deletes a clone in its skills dir; `Sev`
  cells such as `P1 - authz` count; secret scans ignore git color/prefix config; G6 always verifies
  large mini-task sets; `diff-hygiene.sh` finds secrets on old `mawk` (Ubuntu 22.04); `hook-guard.sh` covers quoted `git`, piped heredocs, `sudo -u`, `bash -e -c`,
  redirects, `case`, `&`.
- From the second review: invalid UTF-8 no longer silences secret scans; install/uninstall keep
  real directories they did not create; hooks stop a slow gate check and ask instead of timing out;
  `(P1)`/`P0/P1` count; more shell forms; `pilot-score.sh` leading zeros; anti-regression flags
  friction rising from zero.
- Follow-up: `hook-guard.sh` follows `"$(...)"`, backticks, `echo ... | bash`, `<<<` and `cd` in
  large commands; honours valid G7 waivers; P0 Refactor no longer skips CONFIRM G3 (docs aligned);
  mini-task verification forks far less.
- Duplicate slash commands: removed the plugin `commands/` dir (it surfaced every stage as
  `dev-workflow:dev-workflow:<stage>`). `install.sh` now generates only the bare `/dev-workflow`
  alias for Claude (stages come from plugin skills) and per-stage commands for Cursor, and
  deletes stale `dev-workflow:*.md` user commands.
- `mini-task.sh verify`: a leading `no OPEN ...` no longer skips the per-clause check
  (`no OPEN P0; P1 remains open` now fails); `verify-dir` flags directory/file overlap in a wave.
- `hook-guard.sh`: `-a/--all` is parsed from the real `git commit` segment; `commit -a` also
  checks unstaged code for CONFIRM G3; secret scan skips checker sources/fixtures in this repo.
- `hook-stop.sh`: tracked worklog edits no longer count as dirty code.

### Added

- **Harness² self-improvement loop (`:evolve`):** added Level-1 (`Propose → Probe → Compose`,
  project-only mid-ticket) and Level-2 (`/dev-workflow:evolve` + `references/harness2.md`)
  evolution across 19 stages.
- Added pure-Bash `bin/experience-log.sh` (telemetry JSONL + `budget --strict` context guard),
  `bin/evolve-eval.sh` (deterministic eval gate), `bin/mini-task.sh` (wave model routing, atomic
  mini-task checklist/evidence verification, and worklog merge), and `bin/lib/json.sh`.
- Added parallel mini-task wave dispatch (`references/parallel-dispatch.md`), cost-optimal host
  model routing (`references/model-routing.md`), 5-pillar per-agent/per-task/mini-task
  anti-drift rules (`references/agent-guardrails.md`), and token-sharing templates
  (`templates/shared-context.md`, `templates/mini-task-packet.md`).
- Added `agents/harness2.md`, `rules/AGENTS.md`, and `hooks.json` (`bin/hook-session.sh`
  `SessionStart` auto-activation, `bin/hook-guard.sh`, `bin/hook-stop.sh`).

### Fixed

- **Claude Code hooks were silent no-ops (behavior change):** `hook-guard.sh` now answers Claude Code
  with `hookSpecificOutput.permissionDecision: "ask"` (top-level `decision: "ask"` is ignored there)
  and passes through with `{}` (never `allow`, which would auto-approve every Bash call);
  `hook-stop.sh` uses `decision: "block"`. Claude Code users now see the commit/push prompts and
  one Stop reminder that were already documented. Antigravity output is unchanged.
- `hook-guard.sh` secret scan now also runs on Trivial tickets and covers `commit -a`; secret
  patterns live in one place (`bin/lib/secrets.sh`) shared with `diff-hygiene.sh`.
- `diff-hygiene.sh`: `model.fit(` / `benefit(` no longer fail as focused tests; the checker-source
  exemption applies only to the plugin repo (a user `tests/install.sh` is secret-scanned); default
  mode also scans untracked files (worklog notes excluded).
- `evolve-eval.sh` syntax-checked only `install.sh` (`bash -n a b` parses `a`); now checks each file.
- `mini-task.sh verify`: `valid` in the Test matrix is word-bounded (`invalid` no longer counts);
  `route` detects Claude Code via `CLAUDE_CODE_CHILD_SESSION` / `CLAUDE_CODE_ENTRYPOINT`.
- `hook-session.sh` (behavior change) now activates only in repos of a dev-workflow project (PROJECT.md
  Repos table, `.dev-workflow.json`, or inside a workspaces root); `DEV_WORKFLOW_HARNESS_ALWAYS=1`
  restores always-on. The telemetry nudge reads `summary --json`.
- `.active-ticket` now records the branch (`branch: <name>`); hooks fall back to it only on that branch,
  and a legacy file never applies on `main`/`master`/`develop`/`trunk`.
- `mini-task.sh`: codex/cursor tiers resolve to `inherit` instead of invented model ids (set
  `DEV_WORKFLOW_MODEL_T1..T3`); Test matrix rejects status words (`edge: TODO`, `invalid=1 failed`)
  but no longer prose like "rejects failed login"; optional `Builder agent` must differ from
  `Reviewer agent`; packets under a P0/P1 worklog require a real Negative control (not N/A).
- `hook-guard.sh` checks `-a/--all` only in the `git commit` segment; `experience-log.sh budget --strict`
  now fails over-budget references instead of only warning.
- Trivial-lane detection is now one shared helper (`bin/lib/trivial.sh`) used by `check-gates.sh`,
  `hook-guard.sh`, and `hook-stop.sh`. It accepts only the canonical
  `Trivial: …, duplicate-scan clean, Risk=P2` line. Bold, `no`, `TBD` and placeholder values no
  longer turn G1–AUDIT into warnings.
- `hook-guard.sh` re-splits `bash -c "…"` bodies on `&&`/`;`/`|`, so `git add . && git push` inside
  `bash -c` is no longer missed.
- `check-gates.sh`: assertion evidence is read only from `## Assertion evidence`; placeholder ledger
  commands and fix-log rows (`…`/`TBD`) are rejected; `Commit SHA` must be a bare 7–40 hex token;
  findings tables accept `id`/`#` headers; `Flag name / N/A:` is parsed by value, not by label;
  AUDIT refuses N/A for C1–C6 when the matching artifact (clarify decisions, plan, impl-log, review,
  migration, feature flag) exists.
- `mini-task.sh`: GREEN result must read as passing (`broken`, `10 failed`, `not ok` are rejected);
  `dag-check` stops at the next section; `merge` replaces a stale slice and coverage row on re-merge;
  `verify-dir` still reports ownership conflicts from packets that fail.
- `experience-log.sh summary --min-tickets N` counts distinct tickets or projects. The SessionStart
  `:evolve` nudge, `:status` and `:evolve` now use it instead of raw event counts.
- `worklog-init.sh` normalizes `--type` (case-insensitive) and rejects invalid `--type`, `--risk`
  and `--ui` values.
- `:build` no longer invokes `:plan` on a Trivial ticket; `:start` follows `mini-task.sh route`
  output instead of restating thresholds, and passes `04-plan.md`, `05-impl-log.md`, and
  `02b-security.md` (P0) to the isolated `:review`.
- `references/risk.md` Trivial threshold note now says `≤ 15 lines`, matching the rule above it.
- `bin/diff-hygiene.sh` no longer skips every path containing `tests/`, which hid `.only` and secrets
  in a project's own test directories; only the plugin's own checker sources are exempt.
- `hook-guard.sh` reads review findings tables with `id`/`#` headers in any case.

### Changed

- **Production guards (Priority 3):**
  - `bin/diff-hygiene.sh` checks test integrity. Newly skipped tests (`.skip`, `xit`,
    `@pytest.mark.skip`, …) fail. New type/lint suppressions (`@ts-ignore`, `as any`,
    `eslint-disable`, `rubocop:disable`, `# noqa`, …) and net removed assertions in test files warn,
    or fail with `--strict`. Markdown files are not scanned for these.
  - `:review` / `references/code-review.md` adds a production-trap class: test-diff integrity,
    pagination tie-breakers and soft-delete/tenant scope, money as float, timezone/DST, P1 web auth
    and session (CSRF, open redirect, rate limit, CORS, cookie flags), and React keys/abort.
  - `:spec` requires legacy-row behaviour, cache/index invalidation, and a concrete contract example
    for DB/API work. `02b-security.md` now carries the built-in OWASP baseline as a table.
  - `:plan` adds an environment preflight, a Wave-1 contract gate (typecheck / schema / migration
    up-down-up) before Wave 2, and a rollback & blast-radius section for migrations and flags.
  - `:build` requires a negative control on P0/P1 (remove the guard → test goes RED) and test-DB
    tests for queries and migrations. `mini-task.sh verify` rejects a placeholder
    `Negative control`, and `merge` copies it into the slice.
  - `:fix` checks `git diff --stat` for scope creep and no longer commits before the re-review;
    `:test` commits once and syncs the SHA.
  - `:test` records production build, typecheck, and migration up-down-up in a new
    `## Production parity` table, plus a standard UI check (1280px and 375px, no console or page
    errors, no unexpected 4xx/5xx, negative auth).
  - `:ship` adds env/config parity, a migration lock guard, and `spa/static` and `mobile/desktop`
    deployment presets.
  - `:audit` C3 requires every coverage `Test path` to be in the ticket diff, or a quoted assertion
    proving the unchanged test covers the new AC.
  - `:decompose` adds an ownership matrix (one owning child per table/route/queue) and a Wave-1
    contract-freeze check.
  - `:learning` fills five conventions agents most often guess wrong.
  - `:evolve` reviews applied rules and proposes a rollback when they add instructions without
    reducing failures.
  - `:status` shows a ticket's loop cost via the new `experience-log.sh summary --ticket`.
  - The BA pass adds concurrency/idempotency and deletion/audit angles.
- `:plan` and `:build` follow `mini-task.sh route` output instead of restating its thresholds.
- Trimmed further to hit the Priority-2 targets: `ba-integrity.md` 126 lines, `clarify` 70, `start` 140.
- Trimmed the instruction text read on every ticket by about 40%, with no rules removed:
  `references/ba-integrity.md` 341 → 195 lines, `skills/clarify/SKILL.md` 130 → 77 (the claim
  example moved to `references/clarify-check.md`), and `skills/start/SKILL.md` 220 → 150.
  `:start` now loads each reference only in the step that uses it.
- Renamed `:conflict` stage to `:clarify` (same G2/G5 role — surface spec-vs-code
  questions and record decisions). Worklog artifact filenames also renamed
  (`03-conflict-*.md` → `03-clarify-*.md`).
- `:spec`, `:plan`, and `:build` no longer hard-refuse when their preferred upstream
  artifact is missing — each now self-analyzes from ticket/code and continues,
  marking the result `Source: self-analyzed (no upstream artifact)`, so any stage
  can be run standalone. `:confirm` and `:audit` still require real human sign-off;
  `:review`/`:test`/`:fix` still require an actual diff to act on.
- `:learning` no longer asks unclear business-purpose questions inline — it opens a
  coaching ticket (`domain-knowledge/coaching-tickets/<NNN>-*.md`, new template
  `templates/domain-knowledge/coaching-ticket.md`) and keeps exploring. `:coaching`
  gained a ticket-answer path: append the answer, re-investigate using it as a lead,
  follow up or self-close (only when the answer doesn't conflict with recorded
  knowledge — contradictions still require explicit user confirm, same as before).
- `:start` no longer dispatches `:learning`/`:coaching` itself — a G0 failure now
  stops `:start` and tells the user to run them directly, then call `:start` again.
  `:learning`/`:coaching` are independent of the delivery pipeline, not steps in it.
- `:clarify` and `:confirm` UX simplified: `:clarify` now asks all open questions as
  one short numbered list (after a multi-angle BA pass — user-facing/data-state/
  consumer angles — documented in `references/ba-integrity.md`) and accepts one
  free-text reply, matching answers to claims itself instead of requiring a
  per-claim structured reply. `:confirm` now summarizes decisions and hands the user
  a pre-filled `CONFIRM G3: <Ticket> <name> <date>` line to edit and send back,
  instead of requiring the phrase to be composed from memory — the anti-forge
  mechanism (a real user message proves sign-off) is unchanged.

### Fixed

- `:coaching` Path A self-close now requires recording exactly which files were
  searched before concluding "no conflict" (`Target` file, `business.md`,
  `glossary.md`) — a bare "none found" with no searched-files trail no longer
  qualifies as a completed check; it falls through to the diff-don't-overwrite
  human-confirm path instead.
- `:clarify`'s free-text answer matching now echoes the matched claim↔answer pairs
  back before writing any `Decision`, so a silently wrong match (plausible with
  ambiguous free text) surfaces before it's recorded, not after.
- `:confirm` now handles a reply that's clearly an agreement but not in the exact
  `CONFIRM G3:` shape — composes the correct line from what the user just said and
  hands it back once more, instead of only repeating the request unhelpfully.

### Documentation

- Added `docs/INSTALL.md` with host paths, isolated install verification, update steps, and troubleshooting.
- Synced README, USER-GUIDE, MARKETPLACE, STRUCTURE, CONTRIBUTING, and host manifests with Type,
  provenance, RED→GREEN evidence, command ledger, G0–G9, and C1–C8 AUDIT behavior.

### Installer

- Added `--claude`, `--cursor`, `--codex`, `--agy`, and `--all` shorthand flags; long-form
  `--host`/`--agent` remains supported and the default is Claude only.
- Cursor and Codex now install all 19 stage skills as live links instead of stale copies/thin pointers.
- Antigravity install now rebuilds, validates, and registers the complete bundle through `agy`.
- Added isolated installer acceptance tests for every host selection and invalid input.
- Enabled model invocation for all 19 Codex-visible skills and completed the validated Codex interface manifest.
- Synchronized install, update, verification, and troubleshooting guidance across all user docs.
- Added a target-aware `uninstall.sh` with exact-path cleanup, Antigravity delegation, modified
  marketplace preservation, and isolated uninstall acceptance tests.
- Added a target-aware `update.sh` with clean-worktree protection, fast-forward-only pulls, host
  refresh, dependency preflight, and isolated update acceptance tests.

### Added
- **Locale:** `references/locale.md` — chat/setup follow user language; gate keywords stay English.
- **Workspace health:** `bin/check-workspace.sh` + `references/workspace-health.md` (W0–W6).
- **Task isolation:** `references/task-isolation.md` — one worklog per ticket; build must not bleed.
- **`/dev-workflow:clean`:** `bin/clean-worklog.sh` archives (or `--purge`) finished ticket worklog only; refuses without G9 unless `--force`.
- **External workspace default:** project homes now prefer `~/.workspaces/<project-slug>/` (outside product repos), while legacy `<root>/workspaces/<slug>/` remains readable.

### Changed
- Docs clarity: `docs/USER-GUIDE.md` as primary guide; README/STRUCTURE/MARKETPLACE/enforce synced to v0.4.
- Template gate labels fixed (`03-qa-log`→G5, `05-impl-log`→G6, `06-review-qa`→G7).
- Naming table: confirm (G3) vs review (G7) vs fix (remediation) vs test (G8) vs clean (post-ship).
- Stage order: `… → review → fix? → test → … → clean?` (`install.sh` STAGES includes `fix` + `clean`).
- **Neutral code review:** `references/code-review.md` — diff-first review for 500 / missing / injection / case defects.
- **`/dev-workflow:fix`:** triage OPEN findings; template `06c-fix-log.md`.
- Review template `06-review-qa.md`: defect class sweep + structured findings table.

---

## [0.4.0] — 2026-08-11

### Added
- **Anti-forge G3:** require `03b-human-confirm.md` + ban AI/tool names; Source: user-message.
- **`--strict` ⇒ `--verify-net`** for CI URL checks.
- **`bin/pilot-score.sh`** machine success bar (all measurable metrics ≥ target).
- **GitHub Actions required-check template** `templates/ci/github-actions-dev-workflow.yml`.
- **Maturity rubric** `references/maturity.md` (every criterion ≥ 8 mapped to controls).
- Stage timeboxes for adoption; Pilot:yes enforce ticket row in pilot log at G9.
- G9 tighter: canary N/A reason ≥10 chars; dashboard URL or query ≥15 chars.

### Changed
- Version `0.4.0`. Pilot template uses machine Scores block.

---

## [0.3.0] — 2026-08-11

### Added
- **CI-native verify** (`--strict` / P0): SHA vs git HEAD, junit/xml parse for failures, optional `--verify-net` HTTP check.
- **P2 soft gates** in checker: G2/G4/G5/G7 warn-only unless `--strict`.
- **P0 security mini-gate:** `02b-security.md` + `references/security.md`.
- **G9 deepened:** canary %, soak time, on-call, SLO/error-budget.
- **Pilot ops guide:** `references/pilot.md` with success bar for 10-ticket proof.

### Changed
- Version `0.3.0` across manifests.
- `07-ship.md`, risk/enforce/workflow docs and skills synced.

---

## [0.2.0] — 2026-08-11

### Added
- **Risk tiers P0/P1/P2** + hard/fast lanes (`references/risk.md`).
- **G9 ship safety** gate: migration / feature flag / monitor / rollback in `07-ship.md`.
- **G3 anti-spoof:** requires literal human phrase `CONFIRM G3: <Ticket> <name> <date>` (P0 also `CONFIRM G3-PM:`).
- **G8 machine evidence:** Commit SHA + CI run URL or junit/xml/log path.
- **Pilot metrics template** `templates/pilot-metrics.md` for 10-ticket before/after measurement.
- Fixtures: `PASS-G9` (+ updated PASS/FAIL G8 for machine evidence + CONFIRM G3).

### Changed
- Version bump to `0.2.0` across all marketplace manifests.
- `check-gates.sh` enforces Risk, CONFIRM G3, machine evidence, G9; P0 implies no G3/G8 WAIVE.
- Fixed doc drift in `conflict-check.md` and `07-ship.md`.
- README / INDEX / skills / checklists synced to G0–G9.

### Notes
- Prior G0–G8 renumber from 0.1.x retained; G9 is new.

---

## [0.1.0] — 2026-08-11

### Added
- **11 stages:** `learning`, `coaching`, `start`, `spec`, `conflict`, `plan`, `build`, `confirm`, `check`, `ship`, `status`.
- **8 gates (G0–G7):** programmatic enforcement via `bin/check-gates.sh`.
- **WAIVE policy:** gate waivers require reason, owner, expiry, and PM sign-off; money/permission/legacy blocked without PM.
- **Multi-project workspaces:** `workspaces/<project-slug>/` auto-created; path resolution via `bin/lib/resolve-paths.sh` (env → `.dev-workflow.json` → git remote → cwd).
- **Artifact templates:** `01-intent`, `02-spec`, `03-conflict-report`, `03-qa-log`, `04-plan`, `05-impl-log`, `06-review-qa`, `07-ship`, `gate-checklist`, `pr-checklist`.
- **Domain knowledge templates:** `PROJECT.md`, `domain-knowledge/{INDEX,architecture,business,glossary,changelog}`, `repos/{NOTES,map-flows,map-models,open-questions}`.
- **Multi-host manifests:** Claude Code (`.claude-plugin/`), Cursor (`.cursor-plugin/` + `plugin.json`), Codex (`.codex-plugin/` + `.agents/plugins/`), Antigravity (`hosts/antigravity/`).
- **`install.sh`:** symlinks shared `references/` and `templates/` into each stage skill; deploys colon commands to `~/.cursor/commands/` and `~/.claude/commands/`; builds Antigravity bundle.
- **Fixtures:** `fixtures/workspaces/demo/` with a failing-gate example for testing the gate checker.
- **Neutral language:** no project-specific names or hardcoded paths in plugin source.
- **Token-optimised docs:** all references and skill files written for minimal AI context load.

[Unreleased]: https://github.com/ninhlee99/dev-workflow/compare/v0.4.0...HEAD
[0.4.0]: https://github.com/ninhlee99/dev-workflow/releases/tag/v0.4.0
[0.3.0]: https://github.com/ninhlee99/dev-workflow/releases/tag/v0.3.0
[0.2.0]: https://github.com/ninhlee99/dev-workflow/releases/tag/v0.2.0
[0.1.0]: https://github.com/ninhlee99/dev-workflow/releases/tag/v0.1.0
