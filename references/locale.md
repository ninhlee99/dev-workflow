# Locale (user language)

Every stage must **setup and reply in the user's language**.

## Setup — auto-detect once per workspace, non-blocking

On the **first `/dev-workflow:*` command run in a workspace**, check `domain-knowledge/INDEX.md`'s
`Chat locale` field:

- **Field already set** to a real value (`vi`, `en`, `ja`, etc., not `[vi|en|ja|…]`) → do not ask
  or announce; use it silently for the rest of this session and future ones.
- **Field missing, placeholder, or `domain-knowledge/` not created yet** → infer immediately in
  priority order so the user does not lose a whole turn just to pick a language:
  1. Explicit `locale: <code>` override in the message, or `DEV_WORKFLOW_LANG` / `LANG`.
  2. Language of the user's current message/brief (e.g., Vietnamese prompt → `vi`, Japanese → `ja`,
     English → `en`).
  3. Only if both 1 and 2 give zero clue (e.g., bare `/dev-workflow:status` with no text and C.UTF-8),
     ask `[LOCALE]` once.
  Write the resolved `Chat locale` to `domain-knowledge/INDEX.md` (single workspace source — do not duplicate it per ticket)
  and prepend one short switch line at the top of the reply, then **proceed immediately**:

```
[LOCALE] Chat language: <lang> (reply "locale: <code>" anytime to switch; gate keywords stay English).
```

## Detect (fallback outside workspace)

Once `Chat locale` is set in `domain-knowledge/INDEX.md`, that value is authoritative — never silently drift across turns unless
the user explicitly says `locale: <code>`. Outside any resolvable workspace, use the same order
(`DEV_WORKFLOW_LANG` / `LANG` → message language → English).

## Reply rules

| Surface | Language |
|---------|----------|
| Chat (questions, verdicts, next steps, coaching) | **User language** |
| Slash-command summaries / status lines | User language |
| Artifact **field labels** / gate keywords (`CONFIRM G3:`, PASS/FAIL, AC-01) | **English** (checker-stable) |
| Free-text notes inside artifacts (Evidence, Note, Why) | User language OK |

## Setup copy

When explaining first-time setup (`:learning`, install hints, missing workspace):
- Speak in user language.
- Keep paths, env var names, commands in original English form (e.g. `DEV_WORKFLOW_WORKSPACES_ROOT`).

## Forbid

- Force English chat when user writes Vietnamese (or any non-English).
- Translate gate phrases (`CONFIRM G3:`) — break checker.
- Invent locale and never ask when ambiguous.
