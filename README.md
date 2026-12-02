<img alt="dev-workflow" src="./assets/logo/logo-light.svg" width="200">

# dev-workflow

[![Version](https://img.shields.io/badge/version-0.4.0-blue)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Hosts](https://img.shields.io/badge/hosts-Claude%20%7C%20Cursor%20%7C%20Codex%20%7C%20Antigravity-purple)](#quick-start)

**[English](README.md)** · [Tiếng Việt](README.vi.md) · [日本語](README.ja.md)

**Requirement-first AI delivery workflow** for Claude Code, Cursor, Codex, and Antigravity: clear specs → human sign-off → TDD → machine-verified evidence → safe ship.

## Why dev-workflow?

Without guardrails, AI coding often misses business rules, drifts from what you asked, or claims "done" without real test proof.

`dev-workflow` solves this by keeping you in control at key checkpoints:

- **Confirm before code**: AI analyzes the spec and codebase first, then pauses for your explicit sign-off (`CONFIRM G3: <name>`).
- **No fake "done"**: Deterministic gate checks verify real git diffs, test runs, and CI/junit evidence — AI cannot self-declare `PASS`.
- **Neutral review & audit**: Reviews diffs independently and checks semantic coherence before shipping.

## Quick start

### 1. Install

```bash
git clone https://github.com/ninhlee99/dev-workflow.git
cd dev-workflow
bash install.sh          # Claude Code (default); add --cursor, --codex, --agy, or --all
```

> Or install directly in Claude Code: `/plugin marketplace add https://github.com/ninhlee99/dev-workflow` → `/plugin install dev-workflow@dev-workflow-marketplace` → `/reload-plugins`.
> Full host setup, updates, and uninstall: [docs/INSTALL.md](./docs/INSTALL.md).

### 2. Run on any project

```text
/dev-workflow TICKET-123 https://tracker/TICKET-123
```

Or without a tracker URL:

```text
/dev-workflow Add rate limiting to the login endpoint
```

First time on a codebase? Run `/dev-workflow:learning` so AI builds domain knowledge before your first ticket.

## How it works

`/dev-workflow` (alias for `:start`) is the single daily entry point: it analyzes once, asks clarifying questions once, waits for your confirmation, then drives implementation through review and testing until the first genuine stop.

```mermaid
%%{init: {"flowchart": {"curve": "basis", "nodeSpacing": 40, "rankSpacing": 55}}}%%
flowchart LR
    start(["/dev-workflow"]):::fast --> spec("spec → clarify<br/>→ confirm → plan"):::default --> build("build"):::fast --> review("review / fix"):::default --> test("test"):::default --> ship("ship → audit"):::gate
    start -. "Trivial P2 fix" .-> build

    classDef default fill:#f9fafb,stroke:#d1d5db,stroke-width:1px,color:#1f2937,rx:12,ry:12;
    classDef fast fill:#5eead4,stroke:#0d9488,stroke-width:2px,color:#134e4a;
    classDef gate fill:#fcd34d,stroke:#b45309,stroke-width:2px,color:#78350f;
    linkStyle default stroke:#d1d5db,stroke-width:1.5px
```

- **Trivial P2 fixes** skip straight to `build` (see [USER-GUIDE §3.2](./docs/USER-GUIDE.md#32-start-a-ticket) for criteria).
- **Large / epic requests** start with `/dev-workflow:decompose`, which splits the work into isolated child tickets and runs this flow per child.

## Commands

### Everyday

| Command | When to use |
|---------|-------------|
| `/dev-workflow <ticket>` | Start and run a ticket end-to-end (`:start`) |
| `/dev-workflow:decompose` | Split an epic or multi-part request into child tickets |
| `/dev-workflow:learning` | Index domain knowledge on a new project |
| `/dev-workflow:coaching` | Teach or correct business rules outside a ticket |
| `/dev-workflow:status` | Check project readiness, gates, and next recommended step |
| `/dev-workflow:clean` | Archive a finished ticket's worklog |

### Stage-by-stage (when running manually)

`:spec` → `:clarify` → `:confirm` → `:plan` → `:build` → `:review` / `:fix` → `:test` → `:ship` → `:audit` (plus `:check` and `:feedback`).
Full reference for all 19 commands and arguments: [docs/USER-GUIDE.md §4](./docs/USER-GUIDE.md#4-commands-cheat-sheet).

## Risk lanes & gates

Every ticket is assigned a Risk tier that controls verification depth, enforced by 10 structural gates (**G0–G9**) and a final semantic **AUDIT**:

| Risk | Scope | Enforcement |
|------|-------|-------------|
| **P0** | Auth, payments, data migrations, security | Hard gates + security review + strict human sign-off |
| **P1** | Core business logic & features | Hard gates + full test & review flow |
| **P2** | Minor UI, docs, small isolated fixes | Fast path (can skip to `build` if trivial) |

See [USER-GUIDE §6](./docs/USER-GUIDE.md#6-gates-g0g9--audit-in-one-table) for the gate table, or [references/risk.md](./references/risk.md) and [references/stage-contract.md](./references/stage-contract.md) for the formal spec.

## Documentation

| Guide | Purpose |
|-------|---------|
| **[docs/USER-GUIDE.md](./docs/USER-GUIDE.md)** | Day-to-day walkthrough: setup, confirm phrase, worklogs, gates, pilot |
| [docs/INSTALL.md](./docs/INSTALL.md) | Install, update, uninstall, and host-specific paths |
| [MARKETPLACE.md](./MARKETPLACE.md) | Host marketplace setup and smoke tests |

**Project & contributor docs:** [STRUCTURE.md](./STRUCTURE.md) · [CONTRIBUTING.md](./CONTRIBUTING.md) · [CHANGELOG.md](./CHANGELOG.md) · [SECURITY.md](./SECURITY.md) · [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md) · [references/](./references/)

## License

[MIT](LICENSE)
