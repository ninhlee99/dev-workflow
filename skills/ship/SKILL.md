---
name: ship
description: >-
  Fill G9 ship safety (migration/flag/canary/soak/on-call/SLO/rollback).
  Run check --min G9 --strict before merge. Never push unless asked.
argument-hint: "<Ticket ID> Run after test — fill 07-ship and check --min G9 --strict"
arguments: [ticket_id]
disable-model-invocation: false
---

# /dev-workflow:ship

Apply `references/skill-quality.md`; this stage owns deployment-specific safety, not generic N/A ceremony.

Apply `references/locale.md` (auto-detect and record `Chat locale` on first workspace command).

1. Require G8 PASS.
2. **Self-analyzed chain check.** Re-check `02-spec.md`, `03-clarify-report.md`, `04-plan.md` for
   any `Source: self-analyzed` header (`:review` should already have surfaced this at G7, but this
   is the last gate before ship — confirm it wasn't missed or silently accepted). For Risk=P0/P1,
   a self-analyzed upstream stage means this ticket never went through real `:spec`/`:clarify`/
   `:confirm` scrutiny; do not fill `07-ship.md` as if it had. Stop and tell the user: name which
   stage was self-analyzed; for Risk=P0, route back to run the missing stage first (never bypass); for Risk=P1, require explicit risk acceptance (or route back). For
   Risk=P2, note it in `07-ship.md` and continue.
3. Fill `07-ship.md` including canary %, soak, on-call, SLO, rollback. **Env / config parity:** grep the diff for newly read env vars/config keys and confirm each is declared in `.env.example`, CI, and infra for every environment. **Migration lock guard:** large `ALTER TABLE` runs with `lock_timeout`/`statement_timeout`, indexes are built `CONCURRENTLY` (or the engine equivalent), backfills are batched.
4. P0: ensure `02b-security.md` PASS.
5. Run `"$DEV_WORKFLOW_PLUGIN/bin/check-gates.sh" <Ticket> --project <slug> --min G9 --strict` for P0/P1 (omit `--strict` for P2/Refactor when optional upstream gates were skipped).
6. If in pilot, append row per `references/pilot.md`.
7. Never push/merge unless user explicitly asks.
8. G9 structural PASS is not final for P0/P1 — run `/dev-workflow:audit <Ticket>` next. Structural
   PASS means every field is present and non-placeholder; it does not mean Rollback actually undoes
   Migration or Decision actually answers Proposal. `:audit` catches that gap and requires a real
   human sign-off (`AUDIT CONFIRM:`), not just an AI verdict. P2 may skip audit (note why).
9. After G9 PASS (P0/P1: after `:audit` PASS too), remind: `/dev-workflow:clean <Ticket>` to
   archive worklog (locale: user language). `:clean` itself only requires G9, not audit — a P2
   ticket that skipped audit can still be cleaned.

## 9/10 controls

First read default `Deployment profile` from `PROJECT.md` when set (`web/service`, `spa/static`, `worker`, `library/package`, `mobile/desktop`, `docs/config`, or custom) so P1/P2 tickets inherit it without re-asking. Presets:

| Case | Canary | Soak |
|---|---|---|
| `library/package`, `docs/config`, internal tools | `N/A (<profile> — no live canary/SLO)` (≥10 chars so G9 stays valid) | `N/A (<profile> — no live canary/SLO)` |
| `spa/static` | `CDN atomic deploy — rollback = previous build` | `CDN atomic deploy — rollback = previous build` |
| `mobile/desktop` (shipped binaries cannot be recalled; rollback = halt rollout / hotfix build) | `Staged store rollout <n>%` | `Store review + crash-free rate ≥ <x>%` |
| P1 with `Has migration? No` and `Flag name: N/A` | `Standard CI rollout (revert commit <sha>)` | `Standard CI rollout (revert commit <sha>)` |

Apply relevant controls; migration rollback addresses deployed data/schema, not only code. Record rollout/rollback authority, observable abort signal, and log `bin/experience-log.sh record --kind ticket_done --project <slug> --ticket <Ticket>` when `G9` passes (unless `DEV_WORKFLOW_TELEMETRY=0`). Never deploy, push, or merge without explicit authority.
