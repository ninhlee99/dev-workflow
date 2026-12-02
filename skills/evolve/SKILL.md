---
name: evolve
description: >-
  Harness² Level-2 self-improvement loop. Aggregates recurring friction from
  bin/experience-log.sh across tickets, proposes minimal project or plugin
  upgrades, proves them with bin/evolve-eval.sh + context budget checks, and
  composes approved changes cleanly.
argument-hint: "[--project <slug> | --plugin] Inspect recurring workflow gaps and evolve rules/skills safely"
arguments: [scope]
disable-model-invocation: false
---

# /dev-workflow:evolve

Apply `references/skill-quality.md`, `references/harness2.md`, and `references/locale.md`.

**Purpose.** Upgrade project knowledge or the `dev-workflow` plugin itself from real failure telemetry — never guess improvements in a vacuum, never relax gates, and never bloat context budgets.

## Flow

1. **Collect telemetry (Experience Store).**
   - Run `bin/experience-log.sh summary --min-tickets 2` (or `--min-count 1` if user passed `--project <slug>` or explicitly targets one symptom) — covers `gate_fail`, `review_fix`, `audit_incoherent`, `fix_loop`, `clarify_round2`, and `ticket_done` outcome telemetry.
   - Run `bin/experience-log.sh budget --strict` to inspect current `AGENTS.md` and `SKILL.md` line headroom.
   - Also scan recent `08-semantic-audit.md` (`INCOHERENT` pairs) and `06c-fix-log.md` (`P0`/`P1` clusters) in active workspaces when `--project` or workspace path is given.
   - If telemetry has zero recurring gaps and user gave no target, report healthy telemetry and stop cleanly.
   - **Anti-regression review:** for each rule applied by an earlier `evolve_applied` event, inspect `events.jsonl` around its `ts` to compare the 5 tickets after it with the 5 before. If it grew `start`/`clarify`/`SKILL.md` line counts but did not reduce `fix_loop`/`gate_fail`/`review_fix` for its pattern, propose rolling it back (same confirm flow as any plugin edit).

2. **Classify scope (Promotion Rule).**
   - Single repo / single project domain trap -> **Project promotion** (`:coaching` update to `domain-knowledge/` or project `PROJECT.md`).
   - Same failure pattern across `>= 2` tickets or `>= 2` projects, OR deterministic checker/hook/skill defect -> **Universal plugin promotion** (targets `skills/`, `rules/`, `templates/`, `references/`, or `bin/`).

3. **Propose (Isolated Meta-Agent when supported).**
   - Invoke an isolated subagent (`research` or `self` with clean context) passing only:
     - `bin/experience-log.sh summary` output
     - `references/harness2.md` rules & budget limits
     - target files to inspect
   - Produce at most `1-3` surgical, falsifiable edits:
     - Root cause -> exact target file -> minimal diff -> why existing tests did not catch it.
     - Keep `rules/AGENTS.md <= 30` lines, `skills/start/SKILL.md <= 250` lines, other `skills/*/SKILL.md <= 180` lines.

4. **Probe (Deterministic Eval Gate).**
   - Before requesting human confirmation (or in an isolated test branch/dry-run if editing plugin), verify baseline with `bin/evolve-eval.sh`.
   - For any plugin edit, draft/test changes and ensure:
     - `bin/evolve-eval.sh` exits `0` (includes `bash -n`, zero `python3`, `budget --strict`, fixtures, all 4 test suites, and `agy plugin validate --strict` if available).
     - No gate (`G0`–`G9`, `AUDIT`) was weakened or bypassed to make checks pass.

5. **Confirm & Compose.**
   - **Project promotion:** apply to `domain-knowledge/` + `changelog` via `:coaching` flow after brief user review.
   - **Plugin promotion:** NEVER auto-finalize universal `skills/`, `rules/`, or `bin/` edits without explicit human sign-off. Present summary (`pattern`, `files`, `budget`, `evolve-eval.sh` result) and ask user to reply:
     `EVOLVE CONFIRM: <your name>`
   - Once confirmed, apply edits, run `bin/evolve-eval.sh` cleanly, run `bash install.sh --<active-host>` if installed locally, and log:
     `bin/experience-log.sh record --kind evolve_applied --project plugin --pattern evolve --gap "<summary>"`
   - Never run `git push` unless explicitly requested.
