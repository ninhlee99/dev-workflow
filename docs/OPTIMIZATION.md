# Optimization notes (2026-12-03)

## Measured

| Metric (bytes) | Before | After |
|---|---|---|
| Skill + agent descriptions (every session) | 4780 | 2171 (-55%) |
| SessionStart message | 273 | 127 (-53%) |
| Full P1 `:start` run, skills + direct references | 149555 | 145801 (-2.5%) |
| Isolated `:review` load | 27919 | 26060 (-6.7%) |

Script timings on the demo fixture: `check-gates.sh --min G9` 1.4s, `check-workspace.sh` 0.16s,
`hook-guard.sh` on a non-git command 0.05s, `hook-session.sh` 0.39s. None justifies an algorithm
rewrite today.

## Proposals (not implemented — each needs a decision)

| # | Proposal | Gain | Cost / risk |
|---|---|---|---|
| 1 | One Type × Risk routing table in `risk.md`; `:start`, `:spec`, `ba-integrity.md` point to it | Removes repeated Refactor/Trivial/P2 prose | Blocked: `:start` step 1 sends a non-P0 Refactor straight to `:build`, its fast-path paragraph says offer and wait |
| 2 | Split `:start` and `:decompose` into a core path plus on-demand references (parallel dispatch, epic fan-out) | Largest per-run saving left | A missed "Reads:" silently drops a rule |
| 3 | Drop the `install.sh` copies in `~/.claude/agents` if the plugin install already exposes the agents | No duplicate agent entries per session | Must be proven on an install.sh-only machine first |
| 4 | `check-gates.sh` split into per-gate files | Maintainability, not speed | 1860 lines of tested logic to move |
| 5 | `:status` shows a one-screen board: ticket, phase, blocking gate, next command | Faster re-orientation | New output to keep in step with the checker |

The plugin has no graphical UI; its "screens" are the chat outputs and script/hook messages.
