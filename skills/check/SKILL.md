---
name: check
description: >-
  Run deterministic structural gates G0–G9 or AUDIT. Supports --strict, --verify-net, and JSON.
argument-hint: "<Ticket ID> [slug?] [G8|G9?] — never invent PASS"
arguments: [ticket_id, project_slug, min_gate]
disable-model-invocation: false
---

# /dev-workflow:check

Apply `references/skill-quality.md`; report deterministic structure/provenance only, never semantic correctness.

Run real checker (`bin/check-gates.sh <Ticket> [--project <slug>] [--min G8|G9|AUDIT] [--strict] [--verify-net] [--json]`).
- Pre-ship: `--min G8`. Pre-merge: `--min G9 --strict`. Ship-final: `--min AUDIT --strict`.
- Use `--json` when summarizing or automating: parse `fails[]`, `warns[]`, `ok`, and group failures by Phase/owning stage (`G0→:learning/:coaching`, `G1→:spec`, `G2/G5→:clarify`, `G3→:confirm`, `G4→:plan`, `G6→:build`, `G7→:review/:fix`, `G8→:test`, `G9→:ship`, `AUDIT→:audit`).
- Never invent PASS; nonzero exit = FAIL. Separate warnings from failures and print exact remediation commands.
