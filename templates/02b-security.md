# Security & contract (P0 required)

Fill when **Risk = P0**. Store as `02b-security.md` in the worklog (copy from this template).

- **Ticket:** [ID]

## Threat note (short)

- **Asset at risk:** money / authz / PII / legacy data / other: …
- **Abuse cases:** …
- **Mitigations:** …

## Secrets / PII

| Check | Status | Notes |
|---|---|---|
| No secrets in code/logs/PR | ☐ PASS ☐ FAIL | |
| PII minimized / masked | ☐ PASS ☐ N/A | |
| Authz rules reviewed | ☐ PASS ☐ N/A | |

## OWASP baseline (`references/security.md` — tick every applicable row)

| Check | Status | Notes |
|---|---|---|
| Authz / IDOR — object-level scope on every lookup/mutation | ☐ PASS ☐ N/A | |
| Injection — bound queries, escaped output, no shell interpolation, URL/path allowlist (SSRF) | ☐ PASS ☐ N/A | |
| Mass-assignment & server-side input bounds | ☐ PASS ☐ N/A | |
| Replay & state safety — idempotency / CSRF / rate limit / locks | ☐ PASS ☐ N/A | |
| Session & redirects — rotation, cookie flags, no open redirect, CORS allowlist | ☐ PASS ☐ N/A | |

## Multi-repo contract (if API/shared types touched)

| Consumer / provider | Contract test / pact / schema | Status |
|---|---|---|
| | | ☐ PASS ☐ N/A |

## Sign-off

- **Dev:** …
- **PM/Security (P0):** …
