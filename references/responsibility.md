# Skill responsibility matrix

Read only when ownership between stages is unclear (`references/skill-quality.md`).

| Skill | Owns | Explicitly does not own |
|---|---|---|
| decompose | epic split decision, dependency map, one epic-level confirm | any child's spec/clarify/code; lowering a child's Risk lane |
| learning | evidence-backed project knowledge bootstrap | ticket requirements or production edits |
| coaching | confirmed knowledge delta + impact list + changelog | silently rewriting active ticket decisions |
| spec | typed/risked requirement model and testable oracles | deciding unresolved business conflicts |
| clarify | type-specific current-vs-intended analysis and decision questions | implementation or invented decisions |
| confirm | provenance of exact authorized human decisions | judging or fabricating those decisions |
| plan | executable, traceable implementation/test tasks | coding or expanding confirmed scope |
| build | scoped RED→GREEN implementation evidence | changing AC to fit code |
| review | independent diff/contract defect analysis | fixing findings or style policing |
| fix | evidence-based finding triage and narrow remediation | bulk cleanup or suppressing valid P0/P1 risk |
| test | execution evidence for every planned/coverage command | treating logs or filenames as assertions |
| check | deterministic structural/provenance enforcement | semantic judgment |
| ship | deployment-specific safety and rollback readiness | push/merge/deploy without authority |
| audit | cross-artifact semantic coherence | redoing review/clarify or passing unresolved pairs |
| status | read-only truthful state and next action | mutation or optimistic gate inference |
| clean | recoverable removal of one resolved worklog | domain knowledge, repos, or unrelated tickets |
| start | one analysis pass + sequencing + stop-point count across stages | any owning stage's verdict, evidence bar, or gate requirement; doing every stage itself or bypassing a refusal |
| evolve | Harness² telemetry synthesis, eval-gated skill/rule upgrades | weakening G0–G9/AUDIT gates or self-approving plugin mutations without `EVOLVE CONFIRM:` |
| feedback | confirmed dev-workflow defect reports filed as GitHub issue(s) | fixing the underlying skill or filing target-product bugs |
