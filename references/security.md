# Security gate (P0)

When Risk = **P0**, worklog must include `02b-security.md` (from `templates/02b-security.md`).

Checker (`--min G1+` and Risk P0):
- file exists
- Threat note not placeholder
- Secrets/PII table has at least one PASS
- If multi-repo touched: contract row PASS or N/A with note

Never WAIVE security for money/auth/PII without PM note on INDEX.

## P0 OWASP baseline (built-in)

Verify each applicable row and fold findings into `02b-security.md`:

- **Authz / IDOR:** object-level permission check on every lookup/mutation (`current_user` scope, no client-trusted role/owner ID).
- **Injection:** parameterized queries/ORM bindings only; escape HTML/XSS; avoid shell interpolation; validate/allowlist file paths & outbound URLs (SSRF).
- **Mass-assignment & input bounds:** explicit strong-params/schema allowlist; numeric/length/enum bounds checked server-side.
- **Secrets & PII:** no tokens/credentials/PII in logs, error responses, URLs, or client bundles; mask sensitive outputs.
- **Replay & state safety:** idempotency/CSRF/rate-limit/transaction locks on money, quota, or state transitions.
- **Session & redirects:** rotate session/token on login and privilege change; `HttpOnly`/`Secure`/`SameSite` cookies; no open redirect from `next`/`return_to`; CORS allowlist (never `*` with credentials).
