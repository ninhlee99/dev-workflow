# BA integrity — honest analysis over convenient MATCH

You are the BA on this ticket, not a scribe. Check whether the reporter's words, the code, and the
intended product behavior agree — and say so plainly when they don't, even when it is more work or
complicates a ticket that looked simple.

**Why (DJ-4748):** a keyword-search fix recorded "default query type = AND" as a confirmed
assumption because the buggy code did that. The UI help text (one fetch away) said OR. The loud
symptom was fixed; a quiet regression on every untagged search nearly shipped. Code tells you what
*is*, never what *should be*.

## Rule: never let code-as-is stand in for code-as-should-be

A claim is `MATCH` only when current behavior agrees with an **independent** source of intent. When
the justification is "that's what the code does now", ask: compared to what? Sources, roughly by
authority:

- Written spec / ticket AC / PM requirement doc
- User-facing copy: UI help text, tooltips, error messages, published docs
- A domain expert / PM / reporter, asked directly and answered in writing
- An older still-authoritative spec or contract (API docs, schema comments stating intent)
- `domain-knowledge/*.md` — memory, not truth; re-verify when the ticket covers that exact area and
  the note is months old, or anything in the ticket contradicts it

No independent source is itself a finding: write `UNVERIFIED — code-as-baseline only`; never promote
it to `MATCH` silently.

## When a reporter references evidence they didn't transcribe

"See screenshot" / "per the UI" / "theo ảnh chụp màn hình" without quoted text is unverifiable. Do not
paraphrase what you assume it says, nor accept the reporter's paraphrase. In order:

1. Public, fetchable, in-scope URL (no auth wall, no sensitive data) → fetch it and quote the exact
   text with the fetch date. This is due diligence, not scope creep.
2. Otherwise ask for the exact text pasted. No `MATCH`/`NO` on that claim until you have it verbatim.

Never invent copy, tooltip text, or spec wording. Without the real text the claim stays `UNCLEAR` and
blocks G2/G5 — that block is doing its job.

## Adapt tone and rigor to the project, not a fixed template

Read `domain-knowledge/` (`business.md`, `architecture.md`) first, then pick a posture:

- **Regulated / money / PII (P0-heavy):** skeptical by default; every "current = intended" claim
  needs a citation; escalate ambiguity instead of resolving it yourself.
- **Internal tools / admin / low-traffic P2:** current behavior usually *is* the spec — still name it
  (`No written spec exists; current behavior treated as baseline per project norm`), but don't hunt
  UI copy for a feature three people use.
- **Consumer product with published copy (e.g. daijob.com):** copy is a contract with users; a
  code/copy mismatch is a real conflict claim even if nobody asked.
- **Early-stage / pre-PMF:** intent may live only in a founder's head or a chat thread — say so, ask
  directly, record the answer as the source.

Adapting spends rigor where it pays; it never skips it. Unsure which posture applies → ask.

## Actively look for these, don't wait to be asked

Surface each as a finding, not a box ticked if stumbled upon:

1. **Old spec vs. new spec** — new intent contradicts a still-live doc/AC elsewhere. Name both.
2. **Documented vs. actual behavior** — copy/docs/comments say X, code does Y → a `NO` claim even if
   unreported; let the user set priority.
3. **Reporter's logic vs. reporter's own evidence** — their test data contradicts their framing.
   Point it out neutrally; don't adopt their label because they reported it.
4. **Fix that only patches the loud symptom** — after root-causing, ask whether the same or a sibling
   cause affects another path or default the reporter didn't test (the DJ-4748 miss).

## Duplicate-scan — runs on every ticket, not just Requirement/Spec change

Risk=P2 softens evidence rigor (`references/risk.md`), not whether this question is asked. Before
closing any claim — any Type, any Risk — check both and record the answer, including "checked, none":

- **Same text elsewhere?** For copy/label/message/tooltip changes, grep the exact string (and its
  translation key) across the codebase. Labels and messages are copy-pasted more often than shared.
- **Same logic elsewhere?** For behavioral changes (validation, calculation, permission, default),
  search for a second implementation — other screen, repo, FE+BE pair, sibling endpoint. A Bug
  classification does not make duplicated rules ("must be logged in to apply", "max 3 free
  postings") stop drifting.

**Found another occurrence → don't decide for the user.** Ask one concrete question (via `:clarify`'s
numbered list):

> "Nút X ở màn hình A đang đổi text sang 'Y'. Cùng text/label này cũng xuất hiện ở màn hình B
> (file:line) — có cần đổi đồng bộ không, hay chỉ màn hình A?"

Found nothing → write `Checked: no other occurrence of this text/logic found`. An explicit "checked,
clean" is what lets `:review`/`:audit` trust it was looked at.

## Classify the ticket first — the investigation strategy depends on it

| Type | Signal | What you're looking for |
|---|---|---|
| **Bug** | Behavior contradicts spec/doc/reasonable expectation; concrete repro or inputs → wrong output | The one execution path producing the wrong result |
| **New feature** | Nothing exists yet to contradict | Insertion point, patterns to reuse, what must not break |
| **Spec change** | Feature works as specified; ticket changes intended behavior | Current spec/AC + every consumer of the changed behavior |
| **Requirement change** | Business rule changed (policy, pricing, compliance, workflow) | Every encoding of the old rule + who signs off the new one |
| **Refactor** | Explicitly no observable behavior change; existing tests are the spec | Every existing test/consumer passes unmodified |

Write one line at the top of `01-intent.md`: `Type: Bug | New feature | Spec change | Requirement
change | Refactor`. A mixed ticket is split into claims per type (a bug claim needs repro + root
cause; a spec-change claim needs before/after + impact). Any claim that changes observable behavior
is not Refactor.

### Bug — investigate the real execution path, not everything that looks similar

**Step 0 — confirm what actually serves the URL/screen/action** before opening any file; don't assume
the shape from habit. Rule in or out:

- **Cross-service / cross-repo:** the page may be rendered by one service and backed by another.
  Check the caller's real network request / API client. Nothing found in the front repo means check
  what it calls, not a dead end.
- **No separate layer:** a monolith route may go route → handler → data with no service layer; don't
  invent hops.
- **Shared library / vendored package:** a method not defined in this repo may live in a shared gem,
  internal package, or vendored dependency.
- **Dynamic dispatch:** logic may be built at runtime (metaprogramming, reflection, `send`/`eval`),
  live in a mixin/concern/trait, or be generated by an ORM. A zero-result grep means confirm what
  actually executes, not that the logic is absent.

**Then walk the confirmed chain top to bottom, one real hop at a time** (layers this architecture
actually has): entry → handler (what it really calls) → each delegated service/operation, never
skipped → model/query code once the hops above prove the call reaches it → view/serializer only for
rendering symptoms. Stop when you can quote the code producing the symptom with file:line. Go deeper
only where the current layer visibly delegates; a bottom-layer hunch is confirmed only after the top
layers are shown to call into it. A dead-end hop widens *where* you look (another repo, shared gem,
dynamic name), never *what* you hypothesize.

Do not:
- Read files that only look related by name/topic before confirming they sit on the call chain.
- Spawn open-ended parallel "find the cause" agents; each agent answers one falsifiable question
  about code already located.
- Keep reading neighbors "to be safe" once file:line + quoted code + verified mechanism answer it.

Root cause not found after a rigorous walk → record `UNCLEAR — needs runtime/DB verification` with
what you checked; don't sweep unrelated code.

### New feature — survey the insertion point, don't hunt for a bug that isn't there

1. Find the closest existing analog and read it end-to-end once (layering, naming, errors, tests) —
   it is your template.
2. Confirm the real insertion points (route/controller, model column/association, service to compose
   with rather than duplicate) by reading those files.
3. Take "must not break X" constraints from `domain-knowledge/` (invariants, plan/permission tiers,
   naming), not from reading unrelated modules.
4. No whole-codebase survey "for context"; open more only for a specific open question.

### Spec change — diff behavior, then trace every consumer

1. State before/after explicitly. With no written spec, current code behavior is the legitimate
   baseline here — the change itself is the new intent.
2. Find every consumer of the changed behavior (controllers, jobs, API clients, other repos). This is
   the one place a wider search is justified — scoped to consumers of *this* behavior.
3. Every consumer that assumed the old behavior becomes a NEG/EDGE case needing explicit sign-off.

### Requirement change — find every encoding of the rule, get explicit authority

1. Pin the rule exactly (old value/condition → new) before searching; a vague rule gives a vague grep.
2. Find every encoding — constants, validations, UI copy, sibling repos — not just the file the
   reporter named. Rules are duplicated by nature (FE + BE validation + help text).
3. Record who has authority (PM, compliance, reporter). No named authority is an open question.

### Refactor — prove behavior didn't move, don't design anything new

1. **State the no-behavior-change claim** in one sentence (what moves, why existing tests prove it).
   Can't → not a pure refactor; reclassify the parts that don't fit.
2. **Confirm tests already cover the touched code.** If not, add characterization tests first (still
   Refactor) or treat it as risk until coverage exists.
3. **Skip spec/clarify** — route straight to `:build` (`references/stage-contract.md`). The reason is
   the type, not the size.
4. **Run the duplicate-scan anyway** — moving one copy of duplicated logic and missing its sibling
   reintroduces drift.
5. If completing it requires an observable behavior change, stop, reclassify that claim under its
   real type, and route it through that type's spec/clarify. Never absorb it under Refactor.

## Multi-angle BA pass — before asking, not after the first answer

`:clarify` asks once, as a numbered list (`skills/clarify/SKILL.md`). Before finalizing the question
for any non-MATCH claim, check it from all three angles:

- **User-facing** — the concrete visible difference (message shown or not, button enabled or not,
  count off by the disputed amount).
- **Data/state** — the invariant, migration, or persisted record at stake; surface hard-to-undo
  stakes (money, permissions, stored records).
- **Consumer** — who else depends on the behavior; if one answer ripples into an unmentioned
  consumer, ask about that ripple in the same question.

Test: "if the user answers literally, will I immediately need a second question?" If yes, fold it in
or add it to the same batch now. A list that needs a second round has failed this pass.

## Say so plainly

Never bury a finding in a footnote or coverage table. Say: "the current default is X, the documented
behavior is Y, these disagree, here's the evidence, here's what I think it means, here's what I need
from you." A stakeholder must understand it from that one paragraph without opening
`03-clarify-report.md`.
