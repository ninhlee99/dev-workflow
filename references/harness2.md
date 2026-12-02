# Harness² (Harness Squared) Architecture

Recursive dual-loop self-improvement for `dev-workflow` without gate drift or context bloat.

## Core Dual Loop

1. **Level 1 — Task-Level Recursion (`Propose → Probe → Compose`, inside a ticket)**
   - Trigger: verify loop fail (`:test` / `:review` / `:fix` pass >= 2) or recurring project trap.
   - **Propose:** root-cause fix + optional 1-line project rule/command improvement.
   - **Probe:** run real checks (`bin/check-gates.sh`, static checks, regression suite, tests).
   - **Compose (Project-only boundary):** land code fix and project-scoped updates (`domain-knowledge/`, repo `PROJECT.md`) only. **NEVER** weaken, skip, or edit plugin `bin/`, `rules/`, `agents/`, `skills/`, `references/`, `templates/`, or `hooks.json` mid-ticket.

2. **Level 2 — Harnessing Recursion (`:evolve`, across tickets)**
   - **1. Experience Store (`bin/experience-log.sh`):** append-only JSONL at `${DEV_WORKFLOW_WORKSPACES_ROOT:-$HOME/.workspaces}/.experience/events.jsonl`. Records `gate_fail` (automatically from non-fixture `bin/check-gates.sh` when `DEV_WORKFLOW_TELEMETRY=1` — enabled by default; set `=0` to opt out), `review_fix`, `audit_incoherent`, `fix_loop`, `clarify_round2`, `ticket_done`, and `evolve_applied`.
   - **2. Telemetry Triggers:** `:status` checks `bin/experience-log.sh summary --min-tickets 2` and nudges `/dev-workflow:evolve` when recurring patterns cross threshold.
   - **3. Isolated Meta-Agent (`Propose`):** when host supports subagents, `:evolve` runs synthesis in a fresh context reading only `experience-log.sh summary`, targeted skill/rule diffs, and `references/harness2.md` (not mid-ticket reasoning).
   - **4. Eval Probe (`bin/evolve-eval.sh`):** deterministic gate run before any plugin edit is accepted:
     - `bash -n` syntax check across `bin/` and `tests/`
     - zero `python3` check in `bin/` and `tests/`
     - `bin/experience-log.sh budget --strict`
     - fixture / pilot checks + `tests/regression.sh`, `tests/install.sh`, `tests/uninstall.sh`, `tests/update.sh`
     - `hosts/antigravity/rebuild.sh` + `agy plugin validate ./hosts/antigravity --strict` (when `agy` installed)
   - **5. Project vs Universal Promotion Rule:**
     - Issue appeared in `1` ticket or `1` repo -> promote to project `domain-knowledge/` (`:coaching`), **not** core plugin.
     - Issue recurred across `>= 2` tickets or `>= 2` projects (`summary --min-tickets 2`) -> eligible for core plugin (`skills/`, `rules/`, `bin/`, `templates/`, `references/`).
   - **6. Context-Bloat Budget Guard (`bin/experience-log.sh budget --strict`):**
     - `rules/AGENTS.md` <= `30` lines
     - `agents/*.md` <= `40` lines
     - `references/*.md` <= `250` lines (enforced under `--strict`)
     - `skills/start/SKILL.md` <= `250` lines
     - every other `skills/*/SKILL.md` <= `180` lines
     - Prefer tightening, replacing dead wording, or extracting to `references/` rather than appending bloat.
     - Anti-regression: `bin/experience-log.sh anti-regression` compares total `fix_loop`/`gate_fail`/`review_fix` events in the 5 tickets after each `evolve_applied` vs the 5 before; if friction fails to drop, propose rollback.
   - **7. Human Sign-Off (`Compose`):** core plugin changes MUST show exact proposed diff, eval output, and wait for human reply:
     `EVOLVE CONFIRM: <name>`
     Never invent confirmation or auto-promote unverified skill edits.
   - **8. Post-Compose Sync:** re-run `bin/evolve-eval.sh`, update installed host plugins (`bash install.sh --<host>` or `bash install.sh --agy`), and log `evolve_applied` to Experience Store.
