# Mini-Task Packet: [MT-001]

- **Task ID:** MT-001
- **Wave:** 1
- **Model tier:** T2-STD (agy flash / claude sonnet / codex+cursor inherit)
- **AC / claim:** AC-01 / C-01
- **Owned files:** `src/example/file.ext`, `tests/example/file_test.ext`
- **Test path:** `tests/example/file_test.ext`
- **Invariants preserved:** rules/scope locked; existing callers/flow unchanged; full AC logic + edge cases covered; existing features green; UI/UX states & tokens intact (or `N/A`)
- **Test matrix:** valid=1 passed; invalid=1 passed; edge=1 passed; security=1 passed (or N/A — pure helper, no untrusted input/auth/I/O)
- **Security check:** passed (injection/authz/leak checked)
- **RED command:** `<exact test command>`
- **RED result:** FAIL — <1-line failure reason proving missing behavior>
- **Why RED proves:** <1-line explanation why failure is behavior-specific, not syntax>
- **GREEN command:** `<exact test command>`
- **GREEN result:** PASS — <summary count / exit 0>
- **Negative control:** <guard removed → RED for the stated reason → restored → GREEN> (P0/P1; `N/A` for P2)
- **Builder agent:** <subagent id/name that wrote this slice>
- **Reviewer agent:** <isolated reviewer subagent id/name — never self>
- **Reviewer tier:** T1-LITE | T2-STD | T3-PRO (`mini-task.sh route --stage mini-review`)
- **Reviewed diff:** `<files / hunk / commit reviewed>`
- **Review findings:** none (or `P0/P1/P2` finding + fix verification — zero `OPEN` `P0`/`P1`)
- **Review verdict:** PASS
- **Shared discovery:** none (or 1-line reusable fact / helper path / fixture quirk for sibling workers)
- **Verdict:** PASS

## Mini-Checklist (100% required before handoff)
- [ ] **Rules & Scope:** Read `shared-context.md` (`Invariants` + `Frozen contracts`); edited strictly inside `Owned files` (zero drive-by changes)
- [ ] **Business Logic & Full Case Matrix:** 100% of `MT-ID` AC + TDD RED->GREEN across Valid, Invalid/Error, Boundary/Edge, and Security cases (`Exit = 0`)
- [ ] **Security & Safety:** Checked injection, authz/IDOR, input bounds, secret/error leak, and race/idempotency (`Security check` non-empty PASS or explicit N/A reason)
- [ ] **Flow & Features:** Existing callers, state transitions, auth/permissions, and regression checks intact
- [ ] **UI / UX:** Exact copy, loading/empty/error/disabled states, tokens/layout, and a11y verified (`N/A` if backend/CLI only)
- [ ] **Independent Peer Review:** Fresh Reviewer verified AC fidelity + 5 invariants + bug hunt (`Review verdict: PASS`, zero `OPEN` `P0`/`P1`)
- [ ] **Hygiene & Gate:** Clean diff, zero debug logs, static checks pass, verified via `bin/mini-task.sh verify`
