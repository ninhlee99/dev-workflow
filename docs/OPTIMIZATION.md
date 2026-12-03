# Optimization notes (2026-12-03)

## Measured

| Metric (bytes) | Before | After |
|---|---|---|
| Skill + agent descriptions (every session) | 4780 | 2171 (-55%) |
| SessionStart message | 273 | 127 (-53%) |
| Full P1 `:start` run, skills + direct references | 149555 | 145801 (-2.5%) |
| Isolated `:review` load | 27919 | 26060 (-6.7%) |

After merging `decompose` into `start`: descriptions 2096; a non-epic P1 run 145174 → 142289 (-2.0%);
an epic run additionally reads `references/epic.md` (9859). The 145801 row above predates the merge.

Script timings on the demo fixture: `check-gates.sh --min G9` 1.4s, `check-workspace.sh` 0.16s,
`hook-guard.sh` on a non-git command 0.05s, `hook-session.sh` 0.39s. None justifies an algorithm
rewrite today.

## Proposals (not implemented — each needs a decision)

| # | Proposal | Gain | Cost / risk |
|---|---|---|---|
| 1 | ~~One routing table~~ | Done: `risk.md` "Single source" | — |
| 2 | ~~Merge `:start` and `:decompose`~~ | Done: one entry point, epic procedure read on match | Epic routing has no live-model test yet |
| 3 | Drop the `install.sh` copies in `~/.claude/agents` if the plugin install already exposes the agents | No duplicate agent entries per session | Must be proven on an install.sh-only machine first |
| 4 | `check-gates.sh` split into per-gate files | Maintainability, not speed | 1860 lines of tested logic to move |
| 5 | `:status` shows a one-screen board: ticket, phase, blocking gate, next command | Faster re-orientation | New output to keep in step with the checker |

The plugin has no graphical UI; its "screens" are the chat outputs and script/hook messages.
