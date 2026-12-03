#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/bin/check-gates.sh"
FIXTURES="$ROOT/fixtures"
PASS=0
FAIL=0
T_OUT="$(mktemp)"
T_ERR="$(mktemp)"

ok() { printf 'PASS: %s\n' "$1"; PASS=$((PASS + 1)); }
bad() { printf 'FAIL: %s\n' "$1"; FAIL=$((FAIL + 1)); }

assert_success() {
  local name="$1"; shift
  if "$@" >"$T_OUT" 2>"$T_ERR"; then ok "$name"; else bad "$name"; fi
}

assert_failure() {
  local name="$1"; shift
  if "$@" >"$T_OUT" 2>"$T_ERR"; then bad "$name"; else ok "$name"; fi
}

assert_failure_output() {
  local name="$1" pattern="$2"; shift 2
  if "$@" >"$T_OUT" 2>"$T_ERR"; then
    bad "$name"
  elif grep -qE "$pattern" "$T_OUT" "$T_ERR"; then
    ok "$name"
  else
    bad "$name"
  fi
}

assert_output() {
  local name="$1" pattern="$2"; shift 2
  if "$@" >"$T_OUT" 2>"$T_ERR" &&
     grep -qE "$pattern" "$T_OUT"; then
    ok "$name"
  else
    bad "$name"
  fi
}

export DEV_WORKFLOW_WORKSPACES_ROOT="$FIXTURES"

assert_output "--json emits valid JSON on PASS" '"ok": true' \
  "$CHECK" PASS-G8 --project demo --min G8 --json

assert_failure "--json preserves nonzero exit on FAIL" \
  "$CHECK" FAIL-G8-failing --project demo --min G8 --json

tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"; rm -f "$T_OUT" "$T_ERR"' EXIT
mkdir -p "$tmp_root/workspaces/demo/worklogs"
cp -R "$FIXTURES/workspaces/demo/PROJECT.md" "$tmp_root/workspaces/demo/"
cp -R "$FIXTURES/workspaces/demo/domain-knowledge" "$tmp_root/workspaces/demo/"
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/TYPE-MISSING"
sed -i.bak '/Type:/d' "$tmp_root/workspaces/demo/worklogs/TYPE-MISSING/INDEX.md"
rm -f "$tmp_root/workspaces/demo/worklogs/TYPE-MISSING/INDEX.md.bak"
export DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/workspaces"

assert_failure "G1 rejects a worklog with no ticket Type" \
  "$CHECK" TYPE-MISSING --project demo --min G1

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/PROVENANCE-MISSING"
find "$tmp_root/workspaces/demo/worklogs/PROVENANCE-MISSING" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/PROVENANCE-MISSING/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/PROVENANCE-MISSING" -name '*.bak' -delete
sed -i.bak '/^## Requirement provenance$/d' \
  "$tmp_root/workspaces/demo/worklogs/PROVENANCE-MISSING/02-spec.md"
rm -f "$tmp_root/workspaces/demo/worklogs/PROVENANCE-MISSING/02-spec.md.bak"

assert_failure_output "G1 rejects requirements without a provenance section" \
  'G1 FAIL:.*Requirement provenance' \
  "$CHECK" PROVENANCE-MISSING --project demo --min G1

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/DISCOVERY-MISSING"
find "$tmp_root/workspaces/demo/worklogs/DISCOVERY-MISSING" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/DISCOVERY-MISSING/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/DISCOVERY-MISSING" -name '*.bak' -delete
sed -i.bak 's/Command discovery proof/Unverified note/' \
  "$tmp_root/workspaces/demo/worklogs/DISCOVERY-MISSING/04-plan.md"
rm -f "$tmp_root/workspaces/demo/worklogs/DISCOVERY-MISSING/04-plan.md.bak"

assert_failure_output "G4 rejects a plan without command discovery proof" \
  'G4 FAIL:.*Command discovery' \
  "$CHECK" DISCOVERY-MISSING --project demo --min G4

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/LEDGER-MISSING"
find "$tmp_root/workspaces/demo/worklogs/LEDGER-MISSING" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/LEDGER-MISSING/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/LEDGER-MISSING" -name '*.bak' -delete
sed -i.bak 's/^## Executed-command ledger$/## Commands omitted/' \
  "$tmp_root/workspaces/demo/worklogs/LEDGER-MISSING/06b-test-evidence.md"
rm -f "$tmp_root/workspaces/demo/worklogs/LEDGER-MISSING/06b-test-evidence.md.bak"

assert_failure_output "G8 rejects test evidence without an executed-command ledger" \
  'G8 FAIL:.*executed-command ledger' \
  "$CHECK" LEDGER-MISSING --project demo --min G8

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/AUDIT-BYPASS"
find "$tmp_root/workspaces/demo/worklogs/AUDIT-BYPASS" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/AUDIT-BYPASS/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/AUDIT-BYPASS" -name '*.bak' -delete
cat >"$tmp_root/workspaces/demo/worklogs/AUDIT-BYPASS/08-semantic-audit.md" <<'EOF'
# 08 Semantic audit
### C1 — Conflict claim Proposal ↔ Decision
☑ INCOHERENT
## Routing
| C1 | :clarify | decision does not answer proposal |
AUDIT CONFIRM: AUDIT-BYPASS Human 2026-08-14
☑ PASS
EOF

assert_failure_output "AUDIT rejects INCOHERENT even when routing and PASS are present" \
  'AUDIT FAIL:.*INCOHERENT' \
  "$CHECK" AUDIT-BYPASS --project demo --min AUDIT

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/AUDIT-NO-EVIDENCE"
find "$tmp_root/workspaces/demo/worklogs/AUDIT-NO-EVIDENCE" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/AUDIT-NO-EVIDENCE/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/AUDIT-NO-EVIDENCE" -name '*.bak' -delete
{
  echo '# 08 Semantic audit'
  for pair in 1 2 3 4 5 6 7 8; do
    echo "### C$pair — pair"
    echo '☑ COHERENT'
    echo '**REASON:** superficially filled reason'
  done
  echo 'AUDIT CONFIRM: AUDIT-NO-EVIDENCE Human 2026-08-14'
  echo '☑ PASS'
} >"$tmp_root/workspaces/demo/worklogs/AUDIT-NO-EVIDENCE/08-semantic-audit.md"

assert_failure_output "AUDIT rejects verdicts without two quoted evidence strings" \
  'AUDIT FAIL:.*quoted evidence' \
  "$CHECK" AUDIT-NO-EVIDENCE --project demo --min AUDIT

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/AUDIT-PASS"
find "$tmp_root/workspaces/demo/worklogs/AUDIT-PASS" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/AUDIT-PASS/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/AUDIT-PASS" -name '*.bak' -delete
{
  echo '# 08 Semantic audit'
  for pair in 1 2 3 4 5 6 7 8; do
    echo "### C$pair — pair"
    echo 'SIDE A: "specific source evidence A"'
    echo 'SIDE B: "specific source evidence B"'
    echo '☑ COHERENT'
    echo '**REASON:** both quoted sides agree on the stated behavior'
  done
  echo 'AUDIT CONFIRM: AUDIT-PASS Human 2026-08-14'
  echo '☑ PASS'
} >"$tmp_root/workspaces/demo/worklogs/AUDIT-PASS/08-semantic-audit.md"

assert_success "AUDIT accepts eight resolved evidence-backed pairs with human sign-off" \
  "$CHECK" AUDIT-PASS --project demo --min AUDIT

# Template-conformance check: an author who fills templates/06b-test-evidence.md's OWN shape
# exactly (not a fixture, not a previously-working example) must reach G8 PASS. This guards
# against template/checker drift that a fixture-only suite can't see — a fixture keeps working
# forever even if the shipped template stops matching what the checker requires (this exact class
# of bug shipped once: templates/06b-test-evidence.md's `**Dev:**` sign-off line was accidentally
# dropped in an editing pass and no fixture caught it, because fixtures don't derive from the
# template file).
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/TEMPLATE-CONFORMANCE"
find "$tmp_root/workspaces/demo/worklogs/TEMPLATE-CONFORMANCE" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/TEMPLATE-CONFORMANCE/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/TEMPLATE-CONFORMANCE" -name '*.bak' -delete
printf '<testsuite tests="3" failures="0"></testsuite>\n' \
  >"$tmp_root/workspaces/demo/worklogs/TEMPLATE-CONFORMANCE/junit.xml"
awk '
  {
    gsub(/\[Feature_Name\]/, "TEMPLATE-CONFORMANCE")
    gsub(/\[ID\]/, "TEMPLATE-CONFORMANCE")
    gsub(/☐ Yes ☐ No \(copy from `02-spec`\)/, "☑ No")
    gsub(/☐ P0 ☐ P1 ☐ P2/, "☑ P1")
    gsub(/\[40-char or short SHA\]/, "abcdef1234567890")
    gsub(/\[https:\/\/… or N\/A-local\]/, "N/A-local")
    gsub(/\[path or URL\]/, "junit.xml")
    gsub(/\[name\]/, "fixture")
    if ($0 ~ /# paste test runner output here/) {
      print "rspec"
      print "Finished in 0.12 seconds"
      print "3 examples, 0 failures"
      next
    }
    gsub(/\| \| \| \| \| \| \| N\/A \|/, "| `rspec` | api | 2026-08-11T10:00Z / 2026-08-11T10:01Z | 0 | raw output above | AC-01 | N/A |")
    gsub(/\| AC-01 \| \| \| \|/, "| AC-01 | test_ac01:1 `expect(success)` | missing success result | assertion passed |")
    gsub(/\| AC-01 \| \| \|/, "| AC-01 | N/A | no UI |")
    gsub(/\| Unit \| \| \| \| \| ☐ PASS ☐ FAIL \|/, "| Unit | 3 | 3 | 0 | 0 | ☑ PASS |")
    gsub(/\*\*Overall:\*\* ☐ PASS \(zero failures\) ☐ FAIL/, "**Overall:** ☑ PASS (zero failures) ☐ FAIL")
    gsub(/\*\*G8 verdict:\*\* ☐ PASS ☐ FAIL/, "**G8 verdict:** ☑ PASS ☐ FAIL")
    print
  }
' "$ROOT/templates/06b-test-evidence.md" \
  >"$tmp_root/workspaces/demo/worklogs/TEMPLATE-CONFORMANCE/06b-test-evidence.md"

assert_success "template-conformance: 06b-test-evidence.md's own shape reaches G8 PASS" \
  "$CHECK" TEMPLATE-CONFORMANCE --project demo --min G8 --strict

if grep -q 'case.*Bug\|Bug)' "$ROOT/references/clarify-check.md" &&
   grep -q 'New feature' "$ROOT/references/clarify-check.md" &&
   grep -q 'Spec change' "$ROOT/references/clarify-check.md" &&
   grep -q 'Requirement change' "$ROOT/references/clarify-check.md"; then
  ok "clarify-check dispatches all four ticket types"
else
  bad "clarify-check dispatches all four ticket types"
fi

# Installed commands are generated from skills/ and must load their SKILL.md.
CMD_TMP="$(mktemp -d)"
(
  eval "$(grep -m1 '^STAGES=' "$ROOT/install.sh")"
  for fn in remove_stale_commands skill_pointer write_command install_entry_command install_stage_commands; do
    eval "$(sed -n "/^$fn()/,/^}/p" "$ROOT/install.sh")"
  done
  PLUGIN_DIR="$ROOT"
  install_stage_commands "$CMD_TMP" test >/dev/null
)
if [[ "$(find "$CMD_TMP" -name 'dev-workflow:*.md' | wc -l | tr -d ' ')" -eq "$(ls "$ROOT"/skills/*/SKILL.md | wc -l | tr -d ' ')" ]] &&
   grep -q "$ROOT/skills/start/SKILL.md" "$CMD_TMP/dev-workflow.md" &&
   grep -q "$ROOT/skills/status/SKILL.md" "$CMD_TMP/dev-workflow:status.md" &&
   grep -q '^argument-hint:' "$CMD_TMP/dev-workflow:review.md" &&
   grep -q "DEV_WORKFLOW_PLUGIN=$ROOT" "$CMD_TMP/dev-workflow:clean.md"; then
  ok "generated commands point at their SKILL.md and plugin dir"
else
  bad "generated commands point at their SKILL.md and plugin dir"
fi
for f in "$CMD_TMP"/*.md; do
  skill="$(grep -oE 'skills/[A-Za-z0-9_-]+/SKILL.md' "$f" | head -1)"
  [[ -z "$skill" || -f "$ROOT/$skill" ]] || bad "$(basename "$f") points at missing $skill"
done
rm -rf "$CMD_TMP"

# 1. Pure-bash --json escapes quotes/backslashes safely (no code injection)
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$tmp_root/workspaces/demo/worklogs/JSON\"SAFE"
find "$tmp_root/workspaces/demo/worklogs/JSON\"SAFE" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G8/JSON"SAFE/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/JSON\"SAFE" -name '*.bak' -delete
assert_output "--json safely escapes quotes in ticket id" '"ticket": "JSON\\"SAFE"' \
  "$CHECK" 'JSON"SAFE' --project demo --min G8 --json

# 2. G8 rejects nonzero exit row in Executed-command ledger
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$tmp_root/workspaces/demo/worklogs/LEDGER-NONZERO"
find "$tmp_root/workspaces/demo/worklogs/LEDGER-NONZERO" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G8/LEDGER-NONZERO/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/LEDGER-NONZERO" -name '*.bak' -delete
sed -i.bak '/| `rspec test_ac01`/a\
| `rubocop` | api | 2026-08-11T10:01Z / 2026-08-11T10:02Z | 1 | failed | AC-01 | N/A |
' "$tmp_root/workspaces/demo/worklogs/LEDGER-NONZERO/06b-test-evidence.md"
rm -f "$tmp_root/workspaces/demo/worklogs/LEDGER-NONZERO/06b-test-evidence.md.bak"
assert_failure_output "G8 rejects nonzero exit row in executed-command ledger" \
  'G8 FAIL:.*nonzero exit' \
  "$CHECK" LEDGER-NONZERO --project demo --min G8

# 3. G8 rejects blank Screenshots on UI ticket under --strict (despite AC-01 in Assertion evidence)
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$tmp_root/workspaces/demo/worklogs/UI-NOSHOT"
find "$tmp_root/workspaces/demo/worklogs/UI-NOSHOT" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G8/UI-NOSHOT/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/UI-NOSHOT" -name '*.bak' -delete
sed -i.bak 's/☐ No/☑ Yes/' "$tmp_root/workspaces/demo/worklogs/UI-NOSHOT/02-spec.md"
printf '\n## QA handoff\n| ID | Field | Oracle type | Oracle value |\n|---|---|---|---|\n| AC-01 | Submit | expected_text | ok |\n## UI states\n| Happy | form | ok |\n' \
  >>"$tmp_root/workspaces/demo/worklogs/UI-NOSHOT/02-spec.md"
sed -i.bak 's/☐ No/☑ Yes/' "$tmp_root/workspaces/demo/worklogs/UI-NOSHOT/06b-test-evidence.md"
printf '\n## UI checklist\n| State | Verified? | How | Note |\n|---|---|---|---|\n| Happy | ☑ | checked | ok |\n' \
  >>"$tmp_root/workspaces/demo/worklogs/UI-NOSHOT/06-review-qa.md"
rm -f "$tmp_root/workspaces/demo/worklogs/UI-NOSHOT"/*.bak
assert_failure_output "G8 --strict rejects UI ticket with empty/N/A Screenshots" \
  'G8 FAIL:.*screenshot' \
  "$CHECK" UI-NOSHOT --project demo --min G8 --strict

# 4. JUnit tests="0" rejected under --strict
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$tmp_root/workspaces/demo/worklogs/JUNIT-ZERO"
find "$tmp_root/workspaces/demo/worklogs/JUNIT-ZERO" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G8/JUNIT-ZERO/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/JUNIT-ZERO" -name '*.bak' -delete
printf '<testsuite tests="0" failures="0"></testsuite>\n' \
  >"$tmp_root/workspaces/demo/worklogs/JUNIT-ZERO/junit-JUNIT-ZERO.xml"
assert_failure_output "G8 --strict rejects JUnit with tests=\"0\"" \
  'G8 FAIL:.*tests="0"' \
  "$CHECK" JUNIT-ZERO --project demo --min G8 --strict

# 5. G7 catches backticked OPEN P0, empty By, unverified UI checklist, and missing fix-log Decision
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$tmp_root/workspaces/demo/worklogs/G7-BACKTICK-OPEN"
find "$tmp_root/workspaces/demo/worklogs/G7-BACKTICK-OPEN" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G8/G7-BACKTICK-OPEN/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/G7-BACKTICK-OPEN" -name '*.bak' -delete
cat >>"$tmp_root/workspaces/demo/worklogs/G7-BACKTICK-OPEN/06-review-qa.md" <<'EOF'

## Code review findings
| ID | Sev | Class | Location | Evidence | Risk | Fix proposal | Status |
|---|---|---|---|---|---|---|---|
| R-01 | `P0` | injection | `a.rb:1` | raw sql | sqli | bind param | `OPEN` |
EOF
assert_failure_output "G7 rejects backticked P0 OPEN finding" \
  'G7 FAIL:.*still OPEN' \
  "$CHECK" G7-BACKTICK-OPEN --project demo --min G7

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$tmp_root/workspaces/demo/worklogs/G7-EMPTY-BY"
find "$tmp_root/workspaces/demo/worklogs/G7-EMPTY-BY" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G8/G7-EMPTY-BY/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/G7-EMPTY-BY" -name '*.bak' -delete
sed -i.bak 's/| AC-01 | unit test + manual | Dev | 2026-08-11 |/| AC-01 | unit test + manual | | 2026-08-11 |/' \
  "$tmp_root/workspaces/demo/worklogs/G7-EMPTY-BY/06-review-qa.md"
rm -f "$tmp_root/workspaces/demo/worklogs/G7-EMPTY-BY/06-review-qa.md.bak"
assert_failure_output "G7 rejects AC evidence row missing By" \
  'G7 FAIL:.*missing How verified or By' \
  "$CHECK" G7-EMPTY-BY --project demo --min G7

# 6. AUDIT C8 stops at ## Summary and rejects low-signal REASON
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G9" "$tmp_root/workspaces/demo/worklogs/AUDIT-C8-TRAP"
find "$tmp_root/workspaces/demo/worklogs/AUDIT-C8-TRAP" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G9/AUDIT-C8-TRAP/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/AUDIT-C8-TRAP" -name '*.bak' -delete
{
  echo '# 08 Semantic audit'
  for pair in 1 2 3 4 5 6 7; do
    echo "### C$pair — pair"
    echo 'SIDE A: "specific source evidence A"'
    echo 'SIDE B: "specific source evidence B"'
    echo '☑ COHERENT'
    echo '**REASON:** both quoted sides agree on the stated behavior'
  done
  echo '### C8 — Fix-log'
  echo '☑ COHERENT'
  echo '**REASON:** tbd tbd tbd'
  echo '## Routing'
  echo '| C8 | "quote one in routing" | "quote two in routing" |'
  echo 'AUDIT CONFIRM: AUDIT-C8-TRAP Human 2026-08-14'
  echo '## Result'
  echo '☑ PASS'
} >"$tmp_root/workspaces/demo/worklogs/AUDIT-C8-TRAP/08-semantic-audit.md"
assert_failure_output "AUDIT isolates C8 from trailing sections and rejects low-signal REASON" \
  'AUDIT FAIL:.*C8 requires' \
  "$CHECK" AUDIT-C8-TRAP --project demo --min AUDIT

# 7. Waiver strictness: expired, substring PM bypass, and cross-gate mention
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$tmp_root/workspaces/demo/worklogs/WAIVE-CHECK"
find "$tmp_root/workspaces/demo/worklogs/WAIVE-CHECK" -type f -name '*.md' -exec \
  sed -i.bak 's/PASS-G8/WAIVE-CHECK/g' {} \;
find "$tmp_root/workspaces/demo/worklogs/WAIVE-CHECK" -name '*.bak' -delete
rm -f "$tmp_root/workspaces/demo/worklogs/WAIVE-CHECK/04-plan.md"
cat >>"$tmp_root/workspaces/demo/worklogs/WAIVE-CHECK/INDEX.md" <<'EOF'
- G4 | money calculation deferred | dev | 2026-12-31 | development note without approval
EOF
assert_failure_output "Waiver rejects 'development' substring masquerading as PM approval" \
  'G4 FAIL:.*missing 04-plan.md' \
  "$CHECK" WAIVE-CHECK --project demo --min G4

# 8. Real git repo SHA resolution from PROJECT.md Repos table (external ~/.workspaces layout)
git_proj="$tmp_root/ext-root/myproj"
real_repo="$tmp_root/real-app"
mkdir -p "$git_proj/domain-knowledge" "$git_proj/worklogs/SHA-REAL" "$real_repo"
git -C "$real_repo" init -q
git -C "$real_repo" config user.email "test@example.com"
git -C "$real_repo" config user.name "Test"
printf 'hello\n' >"$real_repo/app.txt"
git -C "$real_repo" add app.txt
git -C "$real_repo" commit -q -m "init"
real_sha="$(git -C "$real_repo" rev-parse HEAD)"
cp -R "$FIXTURES/workspaces/demo/domain-knowledge/INDEX.md" "$git_proj/domain-knowledge/"
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8/"* "$git_proj/worklogs/SHA-REAL/"
mv "$git_proj/worklogs/SHA-REAL/junit-PASS-G8.xml" "$git_proj/worklogs/SHA-REAL/junit-SHA-REAL.xml"
find "$git_proj/worklogs/SHA-REAL" -type f -name '*.md' -exec \
  sed -i.bak -e 's/PASS-G8/SHA-REAL/g' -e "s/abcdef1234567890/$real_sha/g" {} \;
find "$git_proj/worklogs/SHA-REAL" -name '*.bak' -delete
cat >"$git_proj/PROJECT.md" <<EOF
# PROJECT: myproj
- **Slug:** \`myproj\`
## Repos
| Repo slug | Path on disk | Role |
|---|---|---|
| real-app | $real_repo | app |
EOF
assert_success "SHA verify resolves external repo via PROJECT.md Repos table" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" SHA-REAL --project myproj --min G8 --strict
printf 'dirty\n' >>"$real_repo/app.txt"
assert_failure_output "G8 --strict fails when resolved git repo has uncommitted tracked edits" \
  'uncommitted tracked changes' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" SHA-REAL --project myproj --min G8 --strict
git -C "$real_repo" checkout -q -- app.txt

cp -R "$git_proj/worklogs/SHA-REAL" "$git_proj/worklogs/SHA-WRONG"
mv "$git_proj/worklogs/SHA-WRONG/junit-SHA-REAL.xml" "$git_proj/worklogs/SHA-WRONG/junit-SHA-WRONG.xml"
find "$git_proj/worklogs/SHA-WRONG" -type f -name '*.md' -exec \
  sed -i.bak -e 's/SHA-REAL/SHA-WRONG/g' -e "s/$real_sha/deadbeef1234/g" {} \;
find "$git_proj/worklogs/SHA-WRONG" -name '*.bak' -delete
assert_failure_output "G8 --strict fails when Commit SHA does not match resolved repo HEAD" \
  'does not match git HEAD' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" SHA-WRONG --project myproj --min G8 --strict

# Expired waiver test
cp -R "$git_proj/worklogs/SHA-REAL" "$git_proj/worklogs/WAIVE-EXPIRED"
mv "$git_proj/worklogs/WAIVE-EXPIRED/junit-SHA-REAL.xml" "$git_proj/worklogs/WAIVE-EXPIRED/junit-WAIVE-EXPIRED.xml"
find "$git_proj/worklogs/WAIVE-EXPIRED" -type f -name '*.md' -exec \
  sed -i.bak 's/SHA-REAL/WAIVE-EXPIRED/g' {} \;
find "$git_proj/worklogs/WAIVE-EXPIRED" -name '*.bak' -delete
rm -f "$git_proj/worklogs/WAIVE-EXPIRED/04-plan.md"
cat >>"$git_proj/worklogs/WAIVE-EXPIRED/INDEX.md" <<'EOF'
- G4 | legacy test setup | dev | 2020-01-01 | PM approved old
EOF
assert_failure_output "Waiver rejects expired expiry date" \
  'WAIVE expired' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" WAIVE-EXPIRED --project myproj --min G4

# G7 unverified UI checklist & unwaived P0 SKIP
cp -R "$git_proj/worklogs/SHA-REAL" "$git_proj/worklogs/G7-P0-SKIP"
mv "$git_proj/worklogs/G7-P0-SKIP/junit-SHA-REAL.xml" "$git_proj/worklogs/G7-P0-SKIP/junit-G7-P0-SKIP.xml"
find "$git_proj/worklogs/G7-P0-SKIP" -type f -name '*.md' -exec \
  sed -i.bak 's/SHA-REAL/G7-P0-SKIP/g' {} \;
find "$git_proj/worklogs/G7-P0-SKIP" -name '*.bak' -delete
cat >>"$git_proj/worklogs/G7-P0-SKIP/06-review-qa.md" <<'EOF'

## Code review findings
| ID | Sev | Class | Location | Evidence | Risk | Fix proposal | Status |
|---|---|---|---|---|---|---|---|
| R-01 | P0 | injection | `a.rb:1` | raw sql | sqli | bind | SKIPPED |
EOF
cat >"$git_proj/worklogs/G7-P0-SKIP/06c-fix-log.md" <<'EOF'
# 06c Fix log
## Triage
| ID | Sev | Class | Location | Decision | Why (1 line) |
|---|---|---|---|---|---|
| R-01 | P0 | injection | a.rb:1 | SKIP | out of time |
EOF
assert_failure_output "G7 rejects P0 SKIP in 06c-fix-log.md without PM waiver" \
  'P0 finding\(s\) marked SKIP without PM waiver' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" G7-P0-SKIP --project myproj --min G7

# 9. Refactor, Trivial, and Small-P1 lanes align with check-gates.sh and clean-worklog.sh
mkdir -p "$git_proj/worklogs/REF-1" "$git_proj/worklogs/TRIV-1"
cp "$git_proj/worklogs/SHA-REAL/INDEX.md" "$git_proj/worklogs/REF-1/INDEX.md"
sed -i.bak 's/SHA-REAL/REF-1/g; s/☑ Bug/☐ Bug/; s/Requirement change/Requirement change ☑ Refactor/' \
  "$git_proj/worklogs/REF-1/INDEX.md"
rm -f "$git_proj/worklogs/REF-1/INDEX.md.bak"
cat >"$git_proj/worklogs/REF-1/02-spec.md" <<'EOF'
# 02 Spec: REF-1
- **Touches UI?** ☐ No
- **Type:** ☑ Refactor
- **Risk:** ☑ P1
No observable behavior change; existing test coverage verified.
EOF
cp "$git_proj/worklogs/SHA-REAL/05-impl-log.md" "$git_proj/worklogs/REF-1/05-impl-log.md"
cp "$git_proj/worklogs/SHA-REAL/06-review-qa.md" "$git_proj/worklogs/REF-1/06-review-qa.md"
cp "$git_proj/worklogs/SHA-REAL/06b-test-evidence.md" "$git_proj/worklogs/REF-1/06b-test-evidence.md"
cp "$FIXTURES/workspaces/demo/worklogs/PASS-G9/07-ship.md" "$git_proj/worklogs/REF-1/07-ship.md"
sed -i.bak 's/SHA-REAL/REF-1/g' "$git_proj/worklogs/REF-1"/*.md
rm -f "$git_proj/worklogs/REF-1"/*.bak
assert_success "Type: Refactor skips clarify/confirm/plan without failing G1..G8" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" REF-1 --project myproj --min G8

cat >"$git_proj/worklogs/TRIV-1/INDEX.md" <<'EOF'
# Worklog INDEX: TRIV-1
- **Risk:** ☑ P2
- Trivial: typo fix in help copy, duplicate-scan clean, Risk=P2
EOF
assert_success "Trivial P2 ticket passes G9 for :clean" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" TRIV-1 --project myproj --min G9
assert_success "clean-worklog.sh archives Trivial P2 ticket without --force" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/clean-worklog.sh" TRIV-1 --project myproj

mkdir -p "$git_proj/worklogs/SMALL-P1"
cp "$git_proj/worklogs/REF-1"/*.md "$git_proj/worklogs/SMALL-P1/"
sed -i.bak 's/REF-1/SMALL-P1/g; s/☑ Refactor/☐ Refactor/; s/☐ Bug/☑ Bug/' "$git_proj/worklogs/SMALL-P1/INDEX.md"
printf '\n- Small-P1 audit exception eligible\n' >>"$git_proj/worklogs/SMALL-P1/INDEX.md"
cp "$FIXTURES/workspaces/demo/worklogs/PASS-G9/02-spec.md" "$git_proj/worklogs/SMALL-P1/02-spec.md"
cp "$FIXTURES/workspaces/demo/worklogs/PASS-G9/03-clarify-report.md" "$git_proj/worklogs/SMALL-P1/03-clarify-report.md"
cp "$FIXTURES/workspaces/demo/worklogs/PASS-G9/03-qa-log.md" "$git_proj/worklogs/SMALL-P1/03-qa-log.md"
cp "$FIXTURES/workspaces/demo/worklogs/PASS-G9/03b-human-confirm.md" "$git_proj/worklogs/SMALL-P1/03b-human-confirm.md"
cp "$FIXTURES/workspaces/demo/worklogs/PASS-G9/04-plan.md" "$git_proj/worklogs/SMALL-P1/04-plan.md"
sed -i.bak 's/PASS-G9/SMALL-P1/g' "$git_proj/worklogs/SMALL-P1"/*.md
rm -f "$git_proj/worklogs/SMALL-P1"/*.bak
assert_output "Small-P1 without --strict warns on missing AUDIT instead of hard-failing" \
  'AUDIT SOFT\(P2\):' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" SMALL-P1 --project myproj --min AUDIT
assert_failure "Small-P1 with --strict still hard-fails missing AUDIT" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" SMALL-P1 --project myproj --min AUDIT --strict

# 10. Pure-bash resolve-paths.sh (.dev-workflow.json marker + non-subshell resolve_worklog_vars)
printf '{\n  "projectSlug": "marker-app"\n}\n' >"$tmp_root/.dev-workflow.json"
(
  source "$ROOT/bin/lib/resolve-paths.sh"
  mslug="$(_dw_slug_from_marker "$tmp_root")"
  [[ "$mslug" == "marker-app" ]]
) && ok "pure-bash _dw_slug_from_marker parses multi-line .dev-workflow.json" || bad "pure-bash _dw_slug_from_marker parses multi-line .dev-workflow.json"
(
  source "$ROOT/bin/lib/resolve-paths.sh"
  DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root"
  resolve_worklog_vars SHA-REAL myproj
  [[ "$DEV_WORKFLOW_PROJECT_HOME" == "$git_proj" && "$DEV_WORKFLOW_PROJECT_SLUG_RESOLVED" == "myproj" ]]
) && ok "resolve_worklog_vars populates project globals without subshell loss" || bad "resolve_worklog_vars populates project globals without subshell loss"

# 11. Template conformance for upgraded 04-plan.md & PROJECT.md Verified commands
cp -R "$git_proj/worklogs/SHA-REAL" "$git_proj/worklogs/PLAN-TPL"
mv "$git_proj/worklogs/PLAN-TPL/junit-SHA-REAL.xml" "$git_proj/worklogs/PLAN-TPL/junit-PLAN-TPL.xml"
find "$git_proj/worklogs/PLAN-TPL" -type f -name '*.md' -exec sed -i.bak 's/SHA-REAL/PLAN-TPL/g' {} \;
find "$git_proj/worklogs/PLAN-TPL" -name '*.bak' -delete
awk '
  {
    gsub(/\[Feature_Name\]/, "PLAN-TPL")
    if ($0 ~ /^\| 1 \| 1 \|/) {
      print "| 1 | 1 | add api | AC-01 | — | T2-STD | `app/api.rb` | `rspec` | checked existing command | ☐ |"
      next
    }
    if ($0 ~ /^\| 2 \| 1 \|/) next
    print
  }
' "$ROOT/templates/04-plan.md" >"$git_proj/worklogs/PLAN-TPL/04-plan.md"
assert_success "template-conformance: upgraded 04-plan.md with Final verification table passes G4" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" PLAN-TPL --project myproj --min G4

cat >>"$git_proj/PROJECT.md" <<'EOF'

## Verified commands (cached by `:learning` / `:plan`)
| Repo | Test (unit/file) | Regression suite | Typecheck / Build | Lint | Verified at |
|---|---|---|---|---|---|
| real-app | `rspec spec/a_spec.rb` | `rspec` | `tsc --noEmit` | `rubocop` | 2026-12-01 |
EOF
(
  source "$ROOT/bin/lib/resolve-paths.sh"
  repos="$(_dw_list_project_repos "$git_proj/PROJECT.md")"
  [[ "$(printf '%s\n' "$repos" | wc -l | tr -d ' ')" -eq 1 && "$repos" == "real-app|$real_repo" ]]
) && ok "PROJECT.md Verified commands table does not pollute _dw_list_project_repos" || bad "PROJECT.md Verified commands table does not pollute _dw_list_project_repos"

# 12. Lifecycle hooks: hook-guard.sh and hook-stop.sh
hook_allow="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"ls -la"}},"cwd":"%s"}' "$real_repo" | "$ROOT/bin/hook-guard.sh")"
[[ "$hook_allow" == '{"decision":"allow"}' ]] && ok "hook-guard allows non-git commands immediately" || bad "hook-guard allows non-git commands immediately"

mkdir -p "$git_proj/worklogs/HOOK-1"
cp "$git_proj/worklogs/SHA-REAL"/*.md "$git_proj/worklogs/HOOK-1/"
sed -i.bak 's/SHA-REAL/HOOK-1/g' "$git_proj/worklogs/HOOK-1"/*.md
rm -f "$git_proj/worklogs/HOOK-1"/*.bak
cat >>"$git_proj/worklogs/HOOK-1/06-review-qa.md" <<'EOF'

## Code review findings
| ID | Sev | Class | Location | Evidence | Risk | Fix proposal | Status |
|---|---|---|---|---|---|---|---|
| R-01 | P0 | injection | a.rb:1 | raw sql | sqli | bind | OPEN |
EOF
git -C "$real_repo" checkout -q -b feat/HOOK-1-fix-login
hook_commit_ask="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"git commit -m test"}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hook_commit_ask" | grep -q '"decision":"ask"' && ok "hook-guard prompts ask on git commit with OPEN P0 finding" || bad "hook-guard prompts ask on git commit with OPEN P0 finding"

rm -f "$git_proj/worklogs/HOOK-1/06b-test-evidence.md"
hook_push_ask="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"git push origin HEAD"}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hook_push_ask" | grep -q '"decision":"ask"' && ok "hook-guard prompts ask on git push when G8 fails" || bad "hook-guard prompts ask on git push when G8 fails"

git -C "$real_repo" checkout -q -b feat/SHA-REAL
hook_push_ok="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"git push origin HEAD"}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
[[ "$hook_push_ok" == '{"decision":"allow"}' ]] && ok "hook-guard allows git push when G8 passes" || bad "hook-guard allows git push when G8 passes"

hook_stop_clean="$(printf '{"terminationReason":"NO_TOOL_CALL","continuationActive":false,"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-stop.sh")"
[[ "$hook_stop_clean" == '{}' ]] && ok "hook-stop allows stop when repo is clean" || bad "hook-stop allows stop when repo is clean"

git -C "$real_repo" checkout -q feat/HOOK-1-fix-login
printf 'dirty\n' >>"$real_repo/app.txt"
printf '# 05 Impl log\n' >"$git_proj/worklogs/HOOK-1/05-impl-log.md"
hook_stop_dirty="$(printf '{"terminationReason":"NO_TOOL_CALL","continuationActive":false,"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-stop.sh")"
printf '%s' "$hook_stop_dirty" | grep -q '"decision":"continue"' && ok "hook-stop asks to continue when dirty code has failing G6" || bad "hook-stop asks to continue when dirty code has failing G6"
hook_cc_stop="$(printf '{"hook_event_name":"Stop","stop_hook_active":false,"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-stop.sh")"
printf '%s' "$hook_cc_stop" | grep -q '"decision":"block"' && ok "hook-stop blocks via Claude Code decision=block" || bad "hook-stop blocks via Claude Code decision=block"

hook_stop_loop="$(printf '{"terminationReason":"NO_TOOL_CALL","continuationActive":true,"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-stop.sh")"
[[ "$hook_stop_loop" == '{}' ]] && ok "hook-stop never loops when continuationActive is true" || bad "hook-stop never loops when continuationActive is true"
git -C "$real_repo" checkout -q -- app.txt

# hook-guard must not mistake "push" inside commit message for a git push action
rm -f "$git_proj/worklogs/HOOK-1/06-review-qa.md"
hook_commit_push_msg="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"git commit -m \"fix push notification bug\""}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
[[ "$hook_commit_push_msg" == '{"decision":"allow"}' ]] && ok "hook-guard ignores 'push' inside git commit -m message" || bad "hook-guard ignores 'push' inside git commit -m message"

# hook-guard Claude Code tool_input.command fallback
hook_cc_push="$(printf '{"tool_input":{"command":"git push origin HEAD"},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hook_cc_push" | grep -q '"permissionDecision":"ask"' && ok "hook-guard asks via Claude Code hookSpecificOutput.permissionDecision" || bad "hook-guard asks via Claude Code hookSpecificOutput.permissionDecision"
hook_cc_ls="$(printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"ls -la"},"cwd":"%s"}' "$real_repo" | "$ROOT/bin/hook-guard.sh")"
[[ "$hook_cc_ls" == '{}' ]] && ok "hook-guard passes through on Claude Code (no auto-approve of Bash)" || bad "hook-guard passes through on Claude Code (no auto-approve of Bash)"

# Negated "not Small-P1" must NOT soften AUDIT
cp -R "$git_proj/worklogs/SMALL-P1" "$git_proj/worklogs/NOT-SMALL-P1"
find "$git_proj/worklogs/NOT-SMALL-P1" -type f -name '*.md' -exec sed -i.bak 's/SMALL-P1/NOT-SMALL-P1/g' {} \;
sed -i.bak 's/- Small-P1 audit exception eligible/- NOT eligible for Small-P1 exception/' "$git_proj/worklogs/NOT-SMALL-P1/INDEX.md"
rm -f "$git_proj/worklogs/NOT-SMALL-P1"/*.bak
assert_failure "negated 'not Small-P1' prose does not soften missing AUDIT" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" NOT-SMALL-P1 --project myproj --min AUDIT

# **REASON**: text (colon outside bold) passes AUDIT
cp -R "$tmp_root/workspaces/demo/worklogs/AUDIT-PASS" "$tmp_root/workspaces/demo/worklogs/AUDIT-COLON"
find "$tmp_root/workspaces/demo/worklogs/AUDIT-COLON" -type f -name '*.md' -exec sed -i.bak 's/AUDIT-PASS/AUDIT-COLON/g' {} \;
sed -i.bak 's/\*\*REASON:\*\*/\*\*REASON\*\*:/g' "$tmp_root/workspaces/demo/worklogs/AUDIT-COLON/08-semantic-audit.md"
find "$tmp_root/workspaces/demo/worklogs/AUDIT-COLON" -name '*.bak' -delete
assert_success "AUDIT accepts **REASON**: with colon outside bold" \
  "$CHECK" AUDIT-COLON --project demo --min AUDIT

# Diff hygiene & static checks unchecked fails G6; checked passes G6
cp -R "$git_proj/worklogs/SHA-REAL" "$git_proj/worklogs/HYGIENE-1"
mv "$git_proj/worklogs/HYGIENE-1/junit-SHA-REAL.xml" "$git_proj/worklogs/HYGIENE-1/junit-HYGIENE-1.xml"
find "$git_proj/worklogs/HYGIENE-1" -type f -name '*.md' -exec sed -i.bak 's/SHA-REAL/HYGIENE-1/g' {} \;
rm -f "$git_proj/worklogs/HYGIENE-1"/*.bak
cat >>"$git_proj/worklogs/HYGIENE-1/05-impl-log.md" <<'EOF'

## Diff hygiene & static checks (before G6 PASS)
- [ ] `git diff --stat` reviewed
EOF
assert_failure_output "G6 fails when Diff hygiene & static checks section has no checked items" \
  'Diff hygiene' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" HYGIENE-1 --project myproj --min G6
sed -i.bak 's/- \[ \]/- [x]/' "$git_proj/worklogs/HYGIENE-1/05-impl-log.md"
rm -f "$git_proj/worklogs/HYGIENE-1/05-impl-log.md.bak"
assert_success "G6 passes when Diff hygiene & static checks has checked item" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" HYGIENE-1 --project myproj --min G6

# 14. Harness² experience-log, telemetry isolation, context budget, and evolve-eval
exp_tmp="$tmp_root/exp-test"
mkdir -p "$exp_tmp"
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tmp" "$ROOT/bin/experience-log.sh" record \
  --kind review_fix --project proj-a --ticket T-1 --pattern missing-null-guard --gap "nil user"
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tmp" "$ROOT/bin/experience-log.sh" record \
  --kind review_fix --project proj-b --ticket T-2 --pattern missing-null-guard --gap "nil session"
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tmp" "$ROOT/bin/experience-log.sh" record \
  --kind gate_fail --project proj-a --ticket T-1 --pattern g8-missing --gap "no test log"

assert_output "experience-log summary --min-count 2 surfaces recurring pattern" \
  'missing-null-guard' \
  env DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tmp" "$ROOT/bin/experience-log.sh" summary --min-count 2

if DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tmp" "$ROOT/bin/experience-log.sh" summary --min-count 2 | grep -q 'g8-missing'; then
  bad "experience-log summary --min-count 2 filters singletons"
else
  ok "experience-log summary --min-count 2 filters singletons"
fi

exp_json="$(DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tmp" "$ROOT/bin/experience-log.sh" summary --min-count 2 --json)"
if printf '%s' "$exp_json" | grep -q '"count":2' && printf '%s' "$exp_json" | grep -q '"projects":2'; then
  ok "experience-log summary --json outputs valid count and project counts"
else
  bad "experience-log summary --json outputs valid count and project counts"
fi

assert_success "experience-log budget --strict passes on plugin" \
  "$ROOT/bin/experience-log.sh" budget --strict

over_plugin="$tmp_root/over-budget-plugin"
mkdir -p "$over_plugin/rules" "$over_plugin/skills/sample"
awk 'BEGIN{for(i=1;i<=35;i++) print "rule line " i}' >"$over_plugin/rules/AGENTS.md"
awk 'BEGIN{for(i=1;i<=185;i++) print "skill line " i}' >"$over_plugin/skills/sample/SKILL.md"
assert_failure_output "experience-log budget --strict rejects over-budget rules and skills" \
  'context-budget violation' \
  env DEV_WORKFLOW_PLUGIN_TARGET="$over_plugin" "$ROOT/bin/experience-log.sh" budget --strict

if [[ -f "$tmp_root/ext-root/.experience/events.jsonl" ]] &&
   grep -q '"kind":"gate_fail"' "$tmp_root/ext-root/.experience/events.jsonl"; then
  ok "check-gates records gate_fail telemetry for non-fixture failures"
else
  bad "check-gates records gate_fail telemetry for non-fixture failures"
fi

if [[ ! -e "$FIXTURES/.experience/events.jsonl" ]]; then
  ok "check-gates does not pollute fixtures/.experience"
else
  bad "check-gates does not pollute fixtures/.experience"
fi

assert_success "evolve-eval.sh --skip-suites passes cleanly" \
  "$ROOT/bin/evolve-eval.sh" --skip-suites

# 15. Parallel mini-task workflow, token-sharing context pack, and smart model routing
assert_output "mini-task route assigns T1-LITE/flash_lite + micro-batch for small P2 refactor" \
  '"tier":"T1-LITE".*"dispatch":"micro-batch".*"agy":"flash_lite".*"claude":"haiku".*"codex":"inherit"' \
  "$ROOT/bin/mini-task.sh" route --risk P2 --type refactor --complexity low --tasks 3 --avg-lines 10 --json

assert_output "mini-task route selects T1-LITE for P2 mini-review and T2-STD for P1 mini-review" \
  '"tier":"T1-LITE".*"agy":"flash_lite"' \
  "$ROOT/bin/mini-task.sh" route --risk P2 --stage mini-review --complexity low --json

assert_output "mini-task route selects T2-STD for P1 mini-review" \
  '"tier":"T2-STD".*"claude":"sonnet"' \
  "$ROOT/bin/mini-task.sh" route --risk P1 --stage mini-review --complexity med --json

assert_output "mini-task route assigns parallel-workers for 12 independent tasks" \
  '"tier":"T2-STD".*"dispatch":"parallel-workers".*"claude":"sonnet"' \
  "$ROOT/bin/mini-task.sh" route --risk P1 --type feature --complexity med --tasks 12 --avg-lines 30 --json

assert_output "mini-task route escalates T2-STD to T3-PRO/opus on retry >= 2" \
  '"tier":"T3-PRO".*"agy":"pro".*"claude":"opus".*"codex":"inherit"' \
  "$ROOT/bin/mini-task.sh" route --risk P1 --type feature --complexity med --retry 2 --json

cp -R "$git_proj/worklogs/HYGIENE-1" "$git_proj/worklogs/MT-TEST"
mv "$git_proj/worklogs/MT-TEST/junit-HYGIENE-1.xml" "$git_proj/worklogs/MT-TEST/junit-MT-TEST.xml"
find "$git_proj/worklogs/MT-TEST" -type f -name '*.md' -exec sed -i.bak 's/HYGIENE-1/MT-TEST/g' {} \;
rm -f "$git_proj/worklogs/MT-TEST"/*.bak
assert_success "mini-task init creates shared-context.md and mini-tasks dir" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/mini-task.sh" init MT-TEST --project myproj

cat >"$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md" <<'EOF'
# Mini-Task Packet: MT-001
- **Task ID:** MT-001
- **Wave:** 1
- **Model tier:** T1-LITE (flash_lite)
- **AC / claim:** AC-01
- **Owned files:** src/a.ts, tests/a.test.ts
- **Test path:** tests/a.test.ts
- **Invariants preserved:** rules/scope locked; existing callers intact; full AC logic + edge cases; UI N/A
- **Test matrix:** valid=2 passed; invalid=2 passed; edge=2 passed; security=1 passed
- **Security check:** passed (input length + injection checks verified)
- **RED command:** npm test tests/a.test.ts
- **RED result:** FAIL — expected 200, got 404
- **Why RED proves:** handler not registered yet
- **GREEN command:** npm test tests/a.test.ts
- **GREEN result:** PASS — 7 passed
- **Negative control:** removed guard -> RED (expected reject, got accept) -> restored -> GREEN
- **Reviewer agent:** reviewer-mt-001
- **Reviewer tier:** T1-LITE
- **Reviewed diff:** src/a.ts, tests/a.test.ts
- **Review findings:** none
- **Review verdict:** PASS
- **Shared discovery:** reuse parseId helper at src/lib/id.ts:10-25
- **Verdict:** PASS
- [x] Rules & Scope: Owned files only
- [x] Business Logic: RED->GREEN full AC (valid/invalid/edge/security)
- [x] Flow & Features: callers intact
- [x] Security & Safety: injection/bounds verified
- [x] UI / UX: N/A backend only
- [x] Independent Peer Review: PASS
EOF

cat >"$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md" <<'EOF'
# Mini-Task Packet: MT-002
- **Task ID:** MT-002
- **Wave:** 1
- **Model tier:** T2-STD (flash)
- **AC / claim:** AC-02
- **Owned files:** src/a.ts, tests/b.test.ts
- **Test path:** tests/b.test.ts
- **Invariants preserved:** rules/flow/logic/features/UI-UX verified
- **Test matrix:** valid=1 passed; invalid=0 passed
- **Security check:** TODO
- **RED command:** npm test tests/b.test.ts
- **RED result:** FAIL — assertion failed
- **Why RED proves:** missing validation
- **GREEN command:** npm test tests/b.test.ts
- **GREEN result:** PASS — 1 passed
- **Negative control:** removed guard -> RED (expected reject, got accept) -> restored -> GREEN
- **Reviewer agent:** self
- **Reviewer tier:** T2-STD
- **Reviewed diff:** src/b.ts
- **Review findings:** DRIFT P1 null check OPEN
- **Review verdict:** FAIL
- **Shared discovery:** none
- **Verdict:** PASS
- [x] Rules & Scope: Owned files only
- [x] Business Logic: RED verified
- [x] Flow & Features: callers intact
- [x] Security & Safety: checks done
- [x] UI / UX: verified states
- [ ] Missing independent peer review
EOF

assert_failure "G6 fails when mini-tasks has self-review, OPEN P1/DRIFT bug, missing security/edge matrix, or wave conflict" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" MT-TEST --project myproj --min G6

sed -i.bak 's/src\/a.ts, tests\/b.test.ts/src\/b.ts, tests\/b.test.ts/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md"
sed -i.bak 's/valid=1 passed; invalid=0 passed/valid=2 passed; invalid=2 passed; edge=1 passed; security=1 passed/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md"
sed -i.bak 's/- \*\*Security check:\*\* TODO/- **Security check:** passed (authz + input bounds checked)/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md"
sed -i.bak 's/- \*\*Reviewer agent:\*\* self/- **Reviewer agent:** reviewer-mt-002/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md"
sed -i.bak 's/- \*\*Review findings:\*\* DRIFT P1 null check OPEN/- **Review findings:** P1 null guard added and retested (FIXED)/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md"
sed -i.bak 's/- \*\*Review verdict:\*\* FAIL/- **Review verdict:** PASS/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md"
sed -i.bak 's/- \[ \] Missing independent peer review/- [x] Independent peer review PASS/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-002.md"
rm -f "$git_proj/worklogs/MT-TEST/mini-tasks"/*.bak

assert_success "mini-task merge aggregates disjoint packets and updates shared blackboard" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/mini-task.sh" merge MT-TEST --project myproj
assert_success "mini-task merge is idempotent on repeated run" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/mini-task.sh" merge MT-TEST --project myproj

if grep -qF '### Slice MT-001' "$git_proj/worklogs/MT-TEST/05-impl-log.md" &&
   grep -qF 'Peer review:** reviewer-mt-001' "$git_proj/worklogs/MT-TEST/05-impl-log.md" &&
   grep -qF 'Test matrix:** valid=2 passed' "$git_proj/worklogs/MT-TEST/05-impl-log.md" &&
   [[ "$(grep -cF -- '- [MT-001] reuse parseId helper' "$git_proj/worklogs/MT-TEST/shared-context.md")" -eq 1 ]]; then
  ok "mini-task merge records peer review, test matrix, avoids duplicate blackboard entries"
else
  bad "mini-task merge records peer review, test matrix, avoids duplicate blackboard entries"
fi

# Verify Slice is placed BEFORE ## Coverage map (not after ## G6)
slice_line="$(grep -n '^### Slice MT-001' "$git_proj/worklogs/MT-TEST/05-impl-log.md" | head -1 | cut -d: -f1)"
cov_line="$(grep -n '^## Coverage map' "$git_proj/worklogs/MT-TEST/05-impl-log.md" | head -1 | cut -d: -f1)"
if [[ -n "$slice_line" && -n "$cov_line" && "$slice_line" -lt "$cov_line" ]]; then
  ok "mini-task merge places slices inside ## Slice log before ## Coverage map"
else
  bad "mini-task merge places slices inside ## Slice log before ## Coverage map"
fi

assert_success "G6 passes when all mini-task packets pass peer review, test matrix, and disjoint check" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" MT-TEST --project myproj --min G6

# Hardened hook-guard compound git push, quote safety, and Trivial:no guard
hook_compound_push="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"git commit -m ok && /usr/bin/git push origin HEAD"}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hook_compound_push" | grep -q '"decision":"ask"' && ok "hook-guard catches compound && /usr/bin/git push" || bad "hook-guard catches compound && /usr/bin/git push"

hook_quoted_semi="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"git commit -m \\"feat; git push origin HEAD\\""}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
[[ "$hook_quoted_semi" == '{"decision":"allow"}' ]] && ok "hook-guard ignores quoted '; git push' inside commit message" || bad "hook-guard ignores quoted '; git push' inside commit message"

# experience-log empty gap does not shift last_evidence into last_gap
exp_gap_dir="$tmp_root/exp-empty-gap"
mkdir -p "$exp_gap_dir"
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_gap_dir" "$ROOT/bin/experience-log.sh" record --kind gate_fail --project p1 --ticket T1 --pattern g8-fail --evidence /tmp/ev1.md
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_gap_dir" "$ROOT/bin/experience-log.sh" record --kind gate_fail --project p2 --ticket T2 --pattern g8-fail --evidence /tmp/ev2.md
exp_gap_json="$(DEV_WORKFLOW_EXPERIENCE_DIR="$exp_gap_dir" "$ROOT/bin/experience-log.sh" summary --min-count 2 --json)"
if printf '%s' "$exp_gap_json" | grep -q '"last_gap":""' && printf '%s' "$exp_gap_json" | grep -q '"last_evidence":"/tmp/ev2.md"'; then
  ok "experience-log preserves empty gap without column shift"
else
  bad "experience-log preserves empty gap without column shift"
fi

# G7 rejects arbitrary unresolved status like WONTFIX & G9 handles colon query & Unicode confirm
cp -R "$tmp_root/workspaces/demo/worklogs/AUDIT-PASS" "$tmp_root/workspaces/demo/worklogs/HARDEN-1"
find "$tmp_root/workspaces/demo/worklogs/HARDEN-1" -type f -name '*.md' -exec sed -i.bak 's/AUDIT-PASS/HARDEN-1/g' {} \;
sed -i.bak 's/CONFIRM G3: HARDEN-1 alice/CONFIRM G3: HARDEN-1 Nguyễn Minh/' "$tmp_root/workspaces/demo/worklogs/HARDEN-1/INDEX.md" "$tmp_root/workspaces/demo/worklogs/HARDEN-1/03b-human-confirm.md"
sed -i.bak 's/AUDIT CONFIRM: HARDEN-1 alice/AUDIT CONFIRM: HARDEN-1 Nguyễn Minh/' "$tmp_root/workspaces/demo/worklogs/HARDEN-1/08-semantic-audit.md"
sed -i.bak 's/Dashboard or log query:.*$/Dashboard or log query: service:api env:prod status:500/' "$tmp_root/workspaces/demo/worklogs/HARDEN-1/07-ship.md"
find "$tmp_root/workspaces/demo/worklogs/HARDEN-1" -name '*.bak' -delete
assert_success "AUDIT/G9 accept Unicode human names and colon-separated Dashboard log query" \
  "$CHECK" HARDEN-1 --project demo --min AUDIT

assert_output "hook-session emits SessionStart Harness² activation injectSteps" \
  '"injectSteps".*Harness.*agent is active' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" bash -c 'printf '\''{"cwd":"%s"}'\'' "$2" | "$1/bin/hook-session.sh"' _ "$ROOT" "$real_repo"

# 16. Zero python3 invocations in bin/ or tests/
if ! grep -rnE '(^|[[:space:]]|`)python3[[:space:]]+-[[:space:]c]' "$ROOT/bin" "$ROOT/tests" >/dev/null 2>&1 &&
   ! grep -rn 'python3' "$ROOT/bin" >/dev/null 2>&1; then
  ok "zero python3 invocations remain in bin/ or tests/"
else
  bad "zero python3 invocations remain in bin/ or tests/"
fi

# 17. Hardened fixes: Claude hooks, hook-stop without 05-impl-log, mini-task verify/route/collision, check-gates G1/G7/G8
hook_cc_session="$(printf '{"hook_event_name":"SessionStart","cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-session.sh")"
printf '%s' "$hook_cc_session" | grep -q '"hookSpecificOutput"' && ok "hook-session emits Claude hookSpecificOutput when Claude payload detected" || bad "hook-session emits Claude hookSpecificOutput when Claude payload detected"

assert_output "mini-task route ignores ambient CODEX_HOME and selects solo-inline for 2-task med P1" \
  '"host":"agy".*"dispatch":"solo-inline"' \
  env -u CLAUDE_CODE_CHILD_SESSION -u CLAUDE_CODE_ENTRYPOINT -u DEV_WORKFLOW_HOST CODEX_HOME="/tmp/codex-home" "$ROOT/bin/mini-task.sh" route --risk P1 --type feature --complexity med --tasks 2 --avg-lines 30 --json

mt_res_dir="$tmp_root/mt-verify-fix"
mkdir -p "$mt_res_dir"
cp "$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md" "$mt_res_dir/MT-001.md"
sed -i.bak 's/- \*\*Review findings:\*\* none/- **Review findings:** fixed OPEN P1 null guard (FIXED)/' "$mt_res_dir/MT-001.md"
rm -f "$mt_res_dir/MT-001.md.bak"
assert_success "mini-task verify accepts resolved 'fixed OPEN P1 (FIXED)' findings note" \
  "$ROOT/bin/mini-task.sh" verify "$mt_res_dir/MT-001.md"

cp "$mt_res_dir/MT-001.md" "$mt_res_dir/MT-002.md"
sed -i.bak 's/MT-001/MT-002/g; s|src/a.ts, tests/a.test.ts|./src/a.ts#L1-20, tests/b.test.ts|' "$mt_res_dir/MT-002.md"
rm -f "$mt_res_dir/MT-002.md.bak"
assert_failure_output "mini-task verify-dir catches normalized same-wave Owned files collision" \
  'ownership conflict' \
  "$ROOT/bin/mini-task.sh" verify-dir "$mt_res_dir"

rm -f "$git_proj/worklogs/HOOK-1/05-impl-log.md"
git -C "$real_repo" checkout -q feat/HOOK-1-fix-login
printf 'dirty-no-impl\n' >>"$real_repo/app.txt"
hook_stop_noimpl="$(printf '{"terminationReason":"NO_TOOL_CALL","continuationActive":false,"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-stop.sh")"
printf '%s' "$hook_stop_noimpl" | grep -q '"decision":"continue"' && ok "hook-stop catches dirty code even when 05-impl-log.md is missing" || bad "hook-stop catches dirty code even when 05-impl-log.md is missing"
git -C "$real_repo" checkout -q -- app.txt

cp -R "$git_proj/worklogs/SHA-REAL" "$git_proj/worklogs/G7-UI-PARTIAL"
mv "$git_proj/worklogs/G7-UI-PARTIAL/junit-SHA-REAL.xml" "$git_proj/worklogs/G7-UI-PARTIAL/junit-G7-UI-PARTIAL.xml"
find "$git_proj/worklogs/G7-UI-PARTIAL" -type f -name '*.md' -exec sed -i.bak 's/SHA-REAL/G7-UI-PARTIAL/g' {} \;
sed -i.bak 's/☐ No/☑ Yes/' "$git_proj/worklogs/G7-UI-PARTIAL/02-spec.md"
printf '\n## QA handoff\n| ID | Field | Oracle type | Oracle value |\n|---|---|---|---|\n| AC-01 | Submit | expected_text | ok |\n## UI states\n| Happy | form | ok |\n' >>"$git_proj/worklogs/G7-UI-PARTIAL/02-spec.md"
printf '\n## UI checklist\n| State | Verified? | How | Note |\n|---|---|---|---|\n| Happy | ☑ | ok | ok |\n| Empty | ☐ | | |\n' >>"$git_proj/worklogs/G7-UI-PARTIAL/06-review-qa.md"
rm -f "$git_proj/worklogs/G7-UI-PARTIAL"/*.bak
assert_failure_output "G7 rejects UI checklist with unchecked rows" \
  'unchecked UI checklist' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" G7-UI-PARTIAL --project myproj --min G7

# 18. Regression coverage for wave 1-3 fixes and helpers
# G5 ignores blank ## WAIVE row; G2 rejects TBD; G4 allows "unverified" in task title; G7 rejects NOT FIXED
cp -R "$git_proj/worklogs/SHA-REAL" "$git_proj/worklogs/WAVE1-GATES"
mv "$git_proj/worklogs/WAVE1-GATES/junit-SHA-REAL.xml" "$git_proj/worklogs/WAVE1-GATES/junit-WAVE1-GATES.xml"
find "$git_proj/worklogs/WAVE1-GATES" -type f -name '*.md' -exec sed -i.bak 's/SHA-REAL/WAVE1-GATES/g' {} \;
rm -f "$git_proj/worklogs/WAVE1-GATES"/*.bak
cat >"$git_proj/worklogs/WAVE1-GATES/03-qa-log.md" <<'EOF'
# 03 QA log: WAVE1-GATES
## Q&A
| # | claim_id | Agent question | Dev answer | Status |
|---|---|---|---|---|
| 1 | C-01 | confirm? | yes | ☑ CONFIRMED |
## WAIVE
| claim_id | Reason | Owner | Expiry (YYYY-MM-DD) | PM note? |
|---|---|---|---|---|
| | | | | ☐ |
EOF
cat >"$git_proj/worklogs/WAVE1-GATES/04-plan.md" <<'EOF'
# 04 Plan: WAVE1-GATES
| # | Wave | Task | AC / claim | Depends on | Model tier | Owned files | DoD / test command | Command discovery proof | Status |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | Fix unverified banner copy | AC-01 | — | T2-STD | `app.txt` | `rspec spec/a.rb` | checked existing command | ☐ |
EOF
assert_success "G5 ignores blank ## WAIVE row and G4 allows 'unverified' in task description" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" WAVE1-GATES --project myproj --min G5

cp -R "$git_proj/worklogs/WAVE1-GATES" "$git_proj/worklogs/WAVE1-G2-TBD"
find "$git_proj/worklogs/WAVE1-G2-TBD" -type f -name '*.md' -exec sed -i.bak 's/WAVE1-GATES/WAVE1-G2-TBD/g' {} \;
rm -f "$git_proj/worklogs/WAVE1-G2-TBD"/*.bak
cat >"$git_proj/worklogs/WAVE1-G2-TBD/03-clarify-report.md" <<'EOF'
# 03 Clarify report: WAVE1-G2-TBD
| claim_id | Type | Source AC | Evidence | Intent source | Proposal | Match? | Decision (verbatim) | Owner | Date |
|---|---|---|---|---|---|---|---|---|---|
| C-01 | Bug | AC-01 | a.rb:1 | spec | fix | ☑ NO | TBD | dev | 2026-12-01 |
EOF
assert_failure_output "G2 rejects TBD placeholder in Decision column" \
  'G2 FAIL:.*NO/UNCLEAR' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" WAVE1-G2-TBD --project myproj --min G2

cp -R "$git_proj/worklogs/WAVE1-GATES" "$git_proj/worklogs/WAVE1-G7-NOTFIXED"
find "$git_proj/worklogs/WAVE1-G7-NOTFIXED" -type f -name '*.md' -exec sed -i.bak 's/WAVE1-GATES/WAVE1-G7-NOTFIXED/g' {} \;
rm -f "$git_proj/worklogs/WAVE1-G7-NOTFIXED"/*.bak
cat >>"$git_proj/worklogs/WAVE1-G7-NOTFIXED/06-review-qa.md" <<'EOF'

## Code review findings
| ID | Sev | Class | Location | Evidence | Risk | Fix proposal | Status |
|---|---|---|---|---|---|---|---|
| R-01 | P1 | missing | a.rb:1 | nil | 500 | guard | NOT FIXED |
EOF
assert_failure_output "G7 rejects 'NOT FIXED' finding status" \
  'G7 FAIL:.*still OPEN' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$CHECK" WAVE1-G7-NOTFIXED --project myproj --min G7

# AUDIT accepts N/A pairs with REASON without fake quotes, and G9 accepts Standard CI for P1 without migration/flag
cp -R "$tmp_root/workspaces/demo/worklogs/AUDIT-PASS" "$tmp_root/workspaces/demo/worklogs/AUDIT-NA-CLEAN"
find "$tmp_root/workspaces/demo/worklogs/AUDIT-NA-CLEAN" -type f -name '*.md' -exec sed -i.bak 's/AUDIT-PASS/AUDIT-NA-CLEAN/g' {} \;
rm -f "$tmp_root/workspaces/demo/worklogs/AUDIT-NA-CLEAN"/*.bak
{
  echo '# 08 Semantic audit'
  for pair in 1 2 3 4 7; do
    echo "### C$pair — pair"
    echo 'SIDE A: "specific source evidence A"'
    echo 'SIDE B: "specific source evidence B"'
    echo '☑ COHERENT'
    echo '**REASON:** both quoted sides agree cleanly'
  done
  for pair in 5 6 8; do
    echo "### C$pair — na pair"
    echo '☑ N/A'
    echo '**REASON:** Has migration or flag or findings absent in this ticket'
  done
  echo 'AUDIT CONFIRM: AUDIT-NA-CLEAN Human 2026-08-14'
  echo '☑ PASS'
} >"$tmp_root/workspaces/demo/worklogs/AUDIT-NA-CLEAN/08-semantic-audit.md"
cat >"$tmp_root/workspaces/demo/worklogs/AUDIT-NA-CLEAN/07-ship.md" <<'EOF'
# 07 Ship: AUDIT-NA-CLEAN
- **Has migration?** ☑ No
- **Flag name / N/A:** N/A — standard release
### Canary / soak
- **Canary %:** Standard CI rollout (no flag/migration)
- **Soak time before 100%:** Standard CI rollout (30m monitor)
### Monitor / alert / SLO
- **Dashboard or log query:** service:api env:prod status:500
- **Alert / owner on-call:** @backend-oncall
- **SLO / error-budget note:** 99.9% availability
### Rollback
- **Rollback steps:** revert commit abcdef1234567890
EOF
assert_success "AUDIT allows N/A pairs without fake quotes and G9 allows Standard CI rollout on P1" \
  "$CHECK" AUDIT-NA-CLEAN --project demo --min AUDIT

# mini-task route, verify security=0 / FIXED; OPEN, and dag-check
assert_output "mini-task route returns solo-inline for tasks=1 and repos=2 triggers parallel-workers" \
  '"dispatch":"solo-inline"' \
  "$ROOT/bin/mini-task.sh" route --risk P1 --tasks 1 --json
assert_output "mini-task route triggers parallel-workers for repos=2" \
  '"dispatch":"parallel-workers"' \
  "$ROOT/bin/mini-task.sh" route --risk P1 --tasks 2 --repos 2 --json

mt_sec0="$tmp_root/mt-sec0"
mkdir -p "$mt_sec0"
cp "$mt_res_dir/MT-001.md" "$mt_sec0/MT-001.md"
sed -i.bak 's/security=1 passed/security=0 passed/' "$mt_sec0/MT-001.md"
rm -f "$mt_sec0/MT-001.md.bak"
assert_failure "mini-task verify rejects security=0 in Test matrix" \
  "$ROOT/bin/mini-task.sh" verify "$mt_sec0/MT-001.md"

cp "$mt_res_dir/MT-001.md" "$mt_sec0/MT-002.md"
sed -i.bak 's/Review findings:\*\* fixed OPEN P1 null guard (FIXED)/Review findings:** R-01 FIXED; R-02 OPEN/' "$mt_sec0/MT-002.md"
rm -f "$mt_sec0/MT-002.md.bak"
assert_failure "mini-task verify rejects mixed 'R-01 FIXED; R-02 OPEN'" \
  "$ROOT/bin/mini-task.sh" verify "$mt_sec0/MT-002.md"

dag_ok="$tmp_root/plan-ok.md"
dag_bad="$tmp_root/plan-cycle.md"
cat >"$dag_ok" <<'EOF'
| # | Wave | Task | AC / claim | Depends on | Model tier | Owned files | DoD / test command | Command discovery proof | Status |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | schema | AC-01 | — | T2-STD | `db.sql` | `test` | checked | ☐ |
| 2 | 2 | api | AC-02 | 1 | T2-STD | `api.ts` | `test` | checked | ☐ |
EOF
cat >"$dag_bad" <<'EOF'
| # | Wave | Task | AC / claim | Depends on | Model tier | Owned files | DoD / test command | Command discovery proof | Status |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | a | AC-01 | 2 | T2-STD | `a.ts` | `test` | checked | ☐ |
| 2 | 1 | b | AC-02 | 1 | T2-STD | `b.ts` | `test` | checked | ☐ |
EOF
assert_success "mini-task dag-check passes valid DAG" "$ROOT/bin/mini-task.sh" dag-check "$dag_ok"
assert_failure "mini-task dag-check catches cycle and wave inversion" "$ROOT/bin/mini-task.sh" dag-check "$dag_bad"

# worklog-init + hook-guard bash -c + nested cwd string safety + diff-hygiene
assert_success "worklog-init initializes ticket skeleton and .active-ticket" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/worklog-init.sh" INIT-1 --project myproj --type Bug --risk P1 --ui no
if [[ -f "$git_proj/worklogs/INIT-1/02-spec.md" ]] && grep -q '☑ Bug' "$git_proj/worklogs/INIT-1/02-spec.md" && [[ "$(head -1 "$git_proj/worklogs/.active-ticket")" == "INIT-1" ]]; then
  ok "worklog-init pre-ticks Type/Risk/UI and sets .active-ticket"
else
  bad "worklog-init pre-ticks Type/Risk/UI and sets .active-ticket"
fi

git -C "$real_repo" checkout -q feat/HOOK-1-fix-login
hook_bash_c="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"bash -c \\"git push origin HEAD\\""}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hook_bash_c" | grep -q '"decision":"ask"' && ok "hook-guard catches bash -c git push" || bad "hook-guard catches bash -c git push"

printf 'it.only("x", () => {});\n' >"$real_repo/foo.test.js"
git -C "$real_repo" add foo.test.js
git -C "$real_repo" commit -q -m "add focused test"
assert_failure "diff-hygiene catches focused test in commit range" \
  "$ROOT/bin/diff-hygiene.sh" --repo "$real_repo" --range HEAD~1..HEAD
git -C "$real_repo" reset -q --hard HEAD~1

# 18. Follow-up fixes: shared Trivial detection, nested bash -c, mini-task GREEN/DAG/merge/verify-dir,
#     experience-log --min-tickets, worklog-init validation, check-gates evidence/AUDIT hardening.
triv_dir="$tmp_root/trivial-cases"
mkdir -p "$triv_dir"
triv_case() {
  local name="$1" expect="$2" line="$3"
  printf '# Worklog INDEX\n- **Risk:** ☑ P2\n%s\n' "$line" >"$triv_dir/INDEX.md"
  if bash -c 'source "$1/bin/lib/trivial.sh"; dw_index_is_trivial "$2"' _ "$ROOT" "$triv_dir/INDEX.md"; then
    [[ "$expect" == yes ]] && ok "$name" || bad "$name"
  else
    [[ "$expect" == no ]] && ok "$name" || bad "$name"
  fi
}
triv_case "trivial: canonical plain line qualifies" yes '- Trivial: typo fix, duplicate-scan clean, Risk=P2'
triv_case "trivial: canonical bold line qualifies" yes '- **Trivial:** typo fix, duplicate-scan clean, Risk=P2'
triv_case "trivial: bold 'no' is rejected" no '- **Trivial:** no'
triv_case "trivial: bold TBD is rejected" no '- **Trivial:** TBD'
triv_case "trivial: empty bold value is rejected" no '- **Trivial:**'
triv_case "trivial: template placeholder is rejected" no '- Trivial: <description>, duplicate-scan clean, Risk=P2'
triv_case "trivial: missing duplicate-scan clean is rejected" no '- Trivial: changed button color'

hook_nested="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"bash -c \\"git add . && git push origin HEAD\\""}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hook_nested" | grep -q '"decision":"ask"' && ok "hook-guard splits bash -c 'git add . && git push'" || bad "hook-guard splits bash -c 'git add . && git push'"

mt_green="$tmp_root/mt-green"
mkdir -p "$mt_green"
for v in 'broken' '10 failed, 2 passed' 'not ok 1 - login'; do
  cp "$mt_res_dir/MT-001.md" "$mt_green/MT-001.md"
  DW_V="$v" awk '/GREEN result:/ { print "- **GREEN result:** " ENVIRON["DW_V"]; next } { print }' "$mt_res_dir/MT-001.md" >"$mt_green/MT-001.md"
  assert_failure "mini-task verify rejects GREEN result '$v'" "$ROOT/bin/mini-task.sh" verify "$mt_green/MT-001.md"
done
awk '/GREEN result:/ { print "- **GREEN result:** 12 passed, 0 failed"; next } { print }' "$mt_res_dir/MT-001.md" >"$mt_green/MT-001.md"
assert_success "mini-task verify accepts GREEN result '12 passed, 0 failed'" "$ROOT/bin/mini-task.sh" verify "$mt_green/MT-001.md"

dag_sections="$tmp_root/plan-sections.md"
cat >"$dag_sections" <<'EOF'
## Tasks

| # | Wave | Task | AC / claim | Depends on | Status |
|---|---|---|---|---|---|
| 1 | 1 | schema | AC-01 | — | ☐ |
| 2 | 2 | api | AC-02 | 1 | ☐ |

## Regression matrix (touched modules)

| Legacy module / flow | Repo | Test command | In plan? |
|---|---|---|---|
| login | api | `npm test` | ☑ |

## Coverage gap (before Build — print)

| AC / claim | Has task? | Note |
|---|---|---|
| AC-01 | ☑ | |
| AC-01 | ☑ | duplicate AC row is fine outside ## Tasks |
EOF
assert_success "mini-task dag-check stops parsing at the next ## section" "$ROOT/bin/mini-task.sh" dag-check "$dag_sections"

mt_impl="$git_proj/worklogs/MT-TEST/05-impl-log.md"
sed -i.bak 's/- \*\*GREEN result:\*\* PASS — 7 passed/- **GREEN result:** PASS — 9 passed/' "$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md"
rm -f "$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md.bak"
env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/mini-task.sh" merge MT-TEST --project myproj >/dev/null 2>&1 || true
if [[ "$(grep -c '^### Slice MT-001 ' "$mt_impl")" -eq 1 ]] && grep -qF 'PASS — 9 passed' "$mt_impl" &&
   ! grep -qF 'PASS — 7 passed' "$mt_impl" && [[ "$(grep -c '(MT-001) |' "$mt_impl")" -eq 1 ]]; then
  ok "mini-task merge replaces a stale slice and coverage row on re-merge"
else
  bad "mini-task merge replaces a stale slice and coverage row on re-merge"
fi

mt_vd="$tmp_root/mt-verify-dir-fail"
mkdir -p "$mt_vd"
cp "$mt_res_dir/MT-001.md" "$mt_vd/MT-001.md"
sed 's/MT-001/MT-002/g; s/- \*\*Reviewer agent:\*\* reviewer-mt-002/- **Reviewer agent:** self/; s/- \*\*Reviewer agent:\*\* reviewer-mt-001/- **Reviewer agent:** self/' "$mt_res_dir/MT-001.md" >"$mt_vd/MT-002.md"
assert_failure_output "mini-task verify-dir still reports ownership conflict from a failing packet" \
  'ownership conflict' "$ROOT/bin/mini-task.sh" verify-dir "$mt_vd"

exp_tk="$tmp_root/exp-min-tickets"
mkdir -p "$exp_tk"
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tk" "$ROOT/bin/experience-log.sh" record --kind gate_fail --project p1 --ticket T1 --pattern g6-fail
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tk" "$ROOT/bin/experience-log.sh" record --kind gate_fail --project p1 --ticket T1 --pattern g6-fail
assert_output "experience-log --min-tickets 2 ignores repeats inside one ticket" 'no pattern meets' \
  env DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tk" "$ROOT/bin/experience-log.sh" summary --min-tickets 2
DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tk" "$ROOT/bin/experience-log.sh" record --kind gate_fail --project p1 --ticket T2 --pattern g6-fail
assert_output "experience-log --min-tickets 2 reports a pattern seen in two tickets" 'g6-fail' \
  env DEV_WORKFLOW_EXPERIENCE_DIR="$exp_tk" "$ROOT/bin/experience-log.sh" summary --min-tickets 2

assert_success "worklog-init normalizes --type bug" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/worklog-init.sh" INIT-2 --project myproj --type bug --risk p2
grep -q '☑ Bug' "$git_proj/worklogs/INIT-2/02-spec.md" && ok "worklog-init ticks normalized Type" || bad "worklog-init ticks normalized Type"
assert_failure "worklog-init rejects unknown --type" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/worklog-init.sh" INIT-3 --project myproj --type hotfix
assert_failure "worklog-init rejects unknown --risk" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/worklog-init.sh" INIT-3 --project myproj --risk P5

demo_wl="$tmp_root/workspaces/demo/worklogs"
cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$demo_wl/G8-SCOPE"
find "$demo_wl/G8-SCOPE" -type f -name '*.md' -exec sed -i.bak 's/PASS-G8/G8-SCOPE/g' {} \;
sed -i.bak 's/^| AC-01 | test_ac01:1 .*$/| AC-01 | | | |/' "$demo_wl/G8-SCOPE/06b-test-evidence.md"
find "$demo_wl/G8-SCOPE" -name '*.bak' -delete
assert_failure_output "G8 ignores screenshot rows when Assertion evidence is blank" \
  'assertion evidence' "$CHECK" G8-SCOPE --project demo --min G8

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$demo_wl/G8-LEDGER"
find "$demo_wl/G8-LEDGER" -type f -name '*.md' -exec sed -i.bak 's/PASS-G8/G8-LEDGER/g' {} \;
sed -i.bak 's/^| `rspec test_ac01` |/| TBD |/' "$demo_wl/G8-LEDGER/06b-test-evidence.md"
find "$demo_wl/G8-LEDGER" -name '*.bak' -delete
assert_failure "G8 rejects placeholder command in executed-command ledger" \
  "$CHECK" G8-LEDGER --project demo --min G8

cp -R "$demo_wl/AUDIT-PASS" "$demo_wl/AUDIT-NA"
find "$demo_wl/AUDIT-NA" -type f -name '*.md' -exec sed -i.bak 's/AUDIT-PASS/AUDIT-NA/g' {} \;
DW_P=2 awk '
  /^###?[[:space:]]+C[0-9]/ { in_p = ($0 ~ ("C" ENVIRON["DW_P"] "([[:space:]]|[[:punct:]]|$)")) }
  in_p && /☑ COHERENT/ { sub(/☑ COHERENT/, "☑ N/A") }
  { print }
' "$demo_wl/AUDIT-NA/08-semantic-audit.md" >"$demo_wl/AUDIT-NA/08.tmp" && mv "$demo_wl/AUDIT-NA/08.tmp" "$demo_wl/AUDIT-NA/08-semantic-audit.md"
find "$demo_wl/AUDIT-NA" -name '*.bak' -delete
assert_failure_output "AUDIT rejects C2 N/A when 04-plan.md exists" \
  'C2 cannot be N/A' "$CHECK" AUDIT-NA --project demo --min AUDIT

audit_na_pair() {
  local dst="$1" pair="$2"
  cp -R "$demo_wl/AUDIT-PASS" "$demo_wl/$dst"
  find "$demo_wl/$dst" -type f -name '*.md' -exec sed -i.bak "s/AUDIT-PASS/$dst/g" {} \;
  find "$demo_wl/$dst" -name '*.bak' -delete
  DW_P="$pair" awk '
    /^###?[[:space:]]+C[0-9]/ { in_p = ($0 ~ ("C" ENVIRON["DW_P"] "([[:space:]]|[[:punct:]]|$)")) }
    in_p && /☑ COHERENT/ { sub(/☑ COHERENT/, "☑ N/A") }
    { print }
  ' "$demo_wl/$dst/08-semantic-audit.md" >"$demo_wl/$dst/08.tmp" && mv "$demo_wl/$dst/08.tmp" "$demo_wl/$dst/08-semantic-audit.md"
}
audit_na_pair AUDIT-FLAG 6
sed -i.bak 's/^- \*\*Flag name \/ N\/A:\*\* N\/A$/- **Flag name \/ N\/A:** checkout_v2/' "$demo_wl/AUDIT-FLAG/07-ship.md"
rm -f "$demo_wl/AUDIT-FLAG/07-ship.md.bak"
assert_failure_output "AUDIT rejects C6 N/A when 07-ship.md names a real flag under the 'Flag name / N/A:' label" \
  'C6 cannot be N/A' "$CHECK" AUDIT-FLAG --project demo --min AUDIT
audit_na_pair AUDIT-NOFLAG 6
assert_success "AUDIT accepts C6 N/A when 07-ship.md flag value is N/A" \
  "$CHECK" AUDIT-NOFLAG --project demo --min AUDIT

cp -R "$FIXTURES/workspaces/demo/worklogs/PASS-G8" "$demo_wl/G8-SHA"
find "$demo_wl/G8-SHA" -type f -name '*.md' -exec sed -i.bak 's/PASS-G8/G8-SHA/g; s/| Commit SHA | abcdef1234567890 |/| Commit SHA | abcdef1 (old) |/' {} \;
find "$demo_wl/G8-SHA" -name '*.bak' -delete
assert_failure_output "G8 rejects a Commit SHA with trailing text" \
  'Commit SHA missing/invalid' "$CHECK" G8-SHA --project demo --min G8

# 19. Priority-3 guards: diff-hygiene test integrity, per-ticket telemetry, negative control.
dh_repo="$tmp_root/dh-repo"
mkdir -p "$dh_repo/tests/unit"
git -C "$dh_repo" init -q
printf 'it("a", () => { expect(1).toBe(1) });\nit("b", () => { expect(2).toBe(2) });\n' >"$dh_repo/tests/unit/a.test.js"
printf 'notes\n' >"$dh_repo/README.md"
git -C "$dh_repo" add -A
git -C "$dh_repo" -c user.email=t@example.com -c user.name=t commit -q -m init
dh_case() { printf '%s\n' "$2" >"$dh_repo/tests/unit/a.test.js"; }
dh_case x 'it.only("a", () => { expect(1).toBe(1) });
it("b", () => { expect(2).toBe(2) });'
assert_failure_output "diff-hygiene catches .only inside a nested tests/ directory" 'focused-test' \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo"
dh_case x 'it.skip("a", () => { expect(1).toBe(1) });
it("b", () => { expect(2).toBe(2) });'
assert_failure_output "diff-hygiene fails a newly skipped test" 'skipped-test' \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo"
dh_case x 'it("a", () => { expect(1).toBe(1) });
it("b", () => {});'
assert_output "diff-hygiene warns on a net removed assertion" 'PASS' "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo"
grep -q 'removed-assertion' "$T_ERR" && ok "diff-hygiene names the removed assertion" || bad "diff-hygiene names the removed assertion"
assert_failure_output "diff-hygiene --strict fails a net removed assertion" 'removed-assertion' \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo" --strict
dh_case x 'it("a", () => { expect(3).toBe(3) });
it("b", () => { expect(2).toBe(2) });'
assert_success "diff-hygiene --strict allows an edited (not removed) assertion" \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo" --strict
dh_case x 'it("a", () => { expect(1).toBe(1) });
it("b", () => { expect(2).toBe(2) });
// @ts-ignore'
assert_failure_output "diff-hygiene --strict fails a new @ts-ignore" 'suppression' \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo" --strict
git -C "$dh_repo" checkout -q -- tests/unit/a.test.js
printf 'Avoid @ts-ignore and it.skip( in docs examples\n' >>"$dh_repo/README.md"
assert_success "diff-hygiene --strict ignores patterns quoted in markdown" \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo" --strict

exp_one="$tmp_root/exp-one-ticket"
mkdir -p "$exp_one"
for t in T9 T9 T8; do
  DEV_WORKFLOW_EXPERIENCE_DIR="$exp_one" "$ROOT/bin/experience-log.sh" record --kind fix_loop --project p1 --ticket "$t" --pattern loop
done
assert_output "experience-log summary --ticket counts only that ticket" '^2[[:space:]]+1[[:space:]]+1[[:space:]]+fix_loop' \
  env DEV_WORKFLOW_EXPERIENCE_DIR="$exp_one" "$ROOT/bin/experience-log.sh" summary --ticket T9

mt_neg="$tmp_root/mt-negctl"
mkdir -p "$mt_neg"
awk '/GREEN result:/ { print; print "- **Negative control:** <guard removed -> RED -> restored -> GREEN>"; next } { print }' \
  "$mt_res_dir/MT-001.md" >"$mt_neg/MT-001.md"
assert_failure_output "mini-task verify rejects a placeholder Negative control" 'Negative control' \
  "$ROOT/bin/mini-task.sh" verify "$mt_neg/MT-001.md"
awk '/GREEN result:/ { print; print "- **Negative control:** removed tenant guard -> RED (403 expected, got 200) -> restored -> GREEN"; next } { print }' \
  "$mt_res_dir/MT-001.md" >"$mt_neg/MT-001.md"
assert_success "mini-task verify accepts a recorded Negative control" \
  "$ROOT/bin/mini-task.sh" verify "$mt_neg/MT-001.md"

# --- Review hardening (Claude hook schema, eval syntax, hygiene false +/-, matrix word bound) ---
hook_cc_stop_loop="$(printf '{"hook_event_name":"Stop","stop_hook_active":true,"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-stop.sh")"
[[ "$hook_cc_stop_loop" == '{}' ]] && ok "hook-stop never loops on Claude Code stop_hook_active" || bad "hook-stop never loops on Claude Code stop_hook_active"

grep -q 'for sh_file in' "$ROOT/bin/evolve-eval.sh" && ok "evolve-eval syntax-checks each script (bash -n a b only parses a)" || bad "evolve-eval syntax-checks each script (bash -n a b only parses a)"

dh_case x 'it("a", () => { expect(1).toBe(1) });
it("b", () => { expect(2).toBe(2) });'
mkdir -p "$dh_repo/src"
printf 'model.fit(X, y)\nbenefit(1)\n' >"$dh_repo/src/train.py"
git -C "$dh_repo" add src/train.py
assert_success "diff-hygiene does not flag model.fit( as a focused test" \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo"
git -C "$dh_repo" rm -qf src/train.py
printf 'KEY="AKIAABCDEFGHIJKLMNOP"\n' >"$dh_repo/tests/install.sh"
git -C "$dh_repo" add tests/install.sh
assert_failure_output "diff-hygiene secret-scans tests/install.sh outside the plugin repo" 'secret' \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo" --staged
git -C "$dh_repo" rm -q --cached tests/install.sh
assert_failure_output "diff-hygiene scans untracked new files by default" 'secret' \
  "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo"
rm -f "$dh_repo/tests/install.sh"

mt_vm="$tmp_root/mt-valid-word"
mkdir -p "$mt_vm"
sed -E 's/^- \*\*Test matrix:\*\*.*/- **Test matrix:** invalid=2 passed; edge=1 passed; security=1 passed/' \
  "$mt_res_dir/MT-001.md" >"$mt_vm/MT-001.md"
assert_failure_output "mini-task verify requires a valid case (invalid does not count)" 'Test matrix' \
  "$ROOT/bin/mini-task.sh" verify "$mt_vm/MT-001.md"
assert_output "mini-task route auto-detects Claude Code via CLAUDE_CODE_CHILD_SESSION" '"host":"claude"' \
  env -u DEV_WORKFLOW_HOST -u CLAUDE_CODE_ENTRYPOINT CLAUDE_CODE_CHILD_SESSION=1 "$ROOT/bin/mini-task.sh" route --json

# hook-guard secret scan: both host schemas, Trivial lane, and commit -a (unstaged tracked edits)
hs_tracked="$(git -C "$real_repo" ls-files | head -1)"
git -C "$real_repo" checkout -q -b feat/HOOKS-1-secret
mkdir -p "$git_proj/worklogs/HOOKS-1" "$git_proj/worklogs/HOOKT-1"
cp "$git_proj/worklogs/SHA-REAL"/*.md "$git_proj/worklogs/HOOKS-1/"
printf 'k="AKIAABCDEFGHIJKLMNOP"\n' >"$real_repo/hs-secret.txt"
git -C "$real_repo" add hs-secret.txt
hs_cc="$(printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"git commit -m x"},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hs_cc" | grep -q '"permissionDecision":"ask".*secret' && ok "hook-guard asks on staged secret (Claude schema)" || bad "hook-guard asks on staged secret (Claude schema)"
hs_agy="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"git commit -m x"}},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hs_agy" | grep -q '"decision":"ask".*secret' && ok "hook-guard asks on staged secret (Antigravity schema)" || bad "hook-guard asks on staged secret (Antigravity schema)"
git -C "$real_repo" checkout -q -b feat/HOOKT-1-typo
printf '# HOOKT-1\n- ☑ P2\n- Trivial: typo fix, duplicate-scan clean, Risk=P2\n' >"$git_proj/worklogs/HOOKT-1/INDEX.md"
hs_triv="$(printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"git commit -m x"},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hs_triv" | grep -q '"permissionDecision":"ask".*secret' && ok "hook-guard secret scan still runs on a Trivial P2 ticket" || bad "hook-guard secret scan still runs on a Trivial P2 ticket"
git -C "$real_repo" rm -q --cached hs-secret.txt && rm -f "$real_repo/hs-secret.txt"
printf 'k="AKIAABCDEFGHIJKLMNOP"\n' >>"$real_repo/$hs_tracked"
hs_am="$(printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"git commit -am x"},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$hs_am" | grep -q '"permissionDecision":"ask".*secret' && ok "hook-guard scans unstaged tracked edits on commit -am" || bad "hook-guard scans unstaged tracked edits on commit -am"
git -C "$real_repo" checkout -q -- "$hs_tracked"
mkdir -p "$dh_repo/worklogs/X-1"
printf 'Review note: found it.only( and debugger; in a.js\n' >"$dh_repo/worklogs/X-1/06-review-qa.md"
assert_success "diff-hygiene skips untracked worklog notes" "$ROOT/bin/diff-hygiene.sh" --repo "$dh_repo"
rm -rf "$dh_repo/worklogs"

# --- Round-2 hardening: session gating, branch-bound .active-ticket, matrix wording, builder!=reviewer, P0/P1 negative control, strict budget
hs_out_repo="$tmp_root/not-a-workflow-repo"
mkdir -p "$hs_out_repo" && git -C "$hs_out_repo" init -q
hs_silent="$(cd "$hs_out_repo" && printf '{"hook_event_name":"SessionStart","cwd":"%s"}' "$hs_out_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-session.sh")"
[[ "$hs_silent" == '{}' ]] && ok "hook-session stays silent outside a dev-workflow repo" || bad "hook-session stays silent outside a dev-workflow repo"
hs_active="$(printf '{"hook_event_name":"SessionStart","cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-session.sh")"
printf '%s' "$hs_active" | grep -q 'additionalContext' && ok "hook-session activates in a repo declared by PROJECT.md" || bad "hook-session activates in a repo declared by PROJECT.md"
hs_forced="$(printf '{"hook_event_name":"SessionStart","cwd":"%s"}' "$hs_out_repo" | DEV_WORKFLOW_HARNESS_ALWAYS=1 DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-session.sh")"
printf '%s' "$hs_forced" | grep -q 'additionalContext' && ok "hook-session DEV_WORKFLOW_HARNESS_ALWAYS=1 opts back in" || bad "hook-session DEV_WORKFLOW_HARNESS_ALWAYS=1 opts back in"

at_file="$git_proj/worklogs/.active-ticket"
at_saved="$(cat "$at_file" 2>/dev/null || true)"
git -C "$real_repo" checkout -q -B main
printf 'HOOK-1\n' >"$at_file"
at_main="$(printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"git push origin HEAD"},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
[[ "$at_main" == '{}' ]] && ok "legacy .active-ticket never gates pushes on main" || bad "legacy .active-ticket never gates pushes on main"
git -C "$real_repo" checkout -q -B chore/cleanup
printf 'HOOK-1\nbranch: feat/other\n' >"$at_file"
at_other="$(printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"git push origin HEAD"},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
[[ "$at_other" == '{}' ]] && ok ".active-ticket recorded for another branch does not apply" || bad ".active-ticket recorded for another branch does not apply"
printf 'HOOK-1\nbranch: chore/cleanup\n' >"$at_file"
at_same="$(printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"git push origin HEAD"},"cwd":"%s"}' "$real_repo" | DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/hook-guard.sh")"
printf '%s' "$at_same" | grep -q '"permissionDecision":"ask"' && ok ".active-ticket on its own branch still gates pushes" || bad ".active-ticket on its own branch still gates pushes"
printf '%s\n' "$at_saved" >"$at_file"
(cd "$real_repo" && env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/worklog-init.sh" INIT-2 --project myproj >/dev/null 2>&1)
grep -qx 'branch: chore/cleanup' "$at_file" && [[ "$(head -1 "$at_file")" == "INIT-2" ]] && ok "worklog-init records the branch in .active-ticket" || bad "worklog-init records the branch in .active-ticket"

mt_r2="$tmp_root/mt-round2"
mkdir -p "$mt_r2"
sed -E 's/^- \*\*Test matrix:\*\*.*/- **Test matrix:** valid=2 passed; invalid=2 passed (rejects failed login); edge=1 passed; security=1 passed/' \
  "$mt_res_dir/MT-001.md" >"$mt_r2/MT-001.md"
assert_success "mini-task verify accepts 'failed' inside a case description" "$ROOT/bin/mini-task.sh" verify "$mt_r2/MT-001.md"
sed -E 's/^- \*\*Test matrix:\*\*.*/- **Test matrix:** valid=2 passed; invalid=2 passed; edge: TODO; security=1 passed/' \
  "$mt_res_dir/MT-001.md" >"$mt_r2/MT-001.md"
assert_failure_output "mini-task verify rejects 'edge: TODO'" 'Test matrix' "$ROOT/bin/mini-task.sh" verify "$mt_r2/MT-001.md"
sed -E 's/^- \*\*Test matrix:\*\*.*/- **Test matrix:** valid=2 passed; invalid=1 failed; edge=1 passed; security=1 passed/' \
  "$mt_res_dir/MT-001.md" >"$mt_r2/MT-001.md"
assert_failure_output "mini-task verify rejects 'invalid=1 failed'" 'Test matrix' "$ROOT/bin/mini-task.sh" verify "$mt_r2/MT-001.md"
mt_rev="$(_mt_rev() { sed -nE 's/^- \*\*Reviewer agent:\*\*[[:space:]]*//p' "$mt_res_dir/MT-001.md" | head -1; }; _mt_rev)"
awk -v r="$mt_rev" '/Reviewer agent:/ { print "- **Builder agent:** " r } { print }' "$mt_res_dir/MT-001.md" >"$mt_r2/MT-001.md"
assert_failure_output "mini-task verify rejects Builder agent == Reviewer agent" 'Builder agent' "$ROOT/bin/mini-task.sh" verify "$mt_r2/MT-001.md"
mkdir -p "$mt_r2/p1/mini-tasks"
printf '# T\n- Risk: ☑ P1\n' >"$mt_r2/p1/INDEX.md"
grep -v 'Negative control' "$mt_res_dir/MT-001.md" >"$mt_r2/p1/mini-tasks/MT-001.md"
assert_failure_output "mini-task verify requires a Negative control on a P1 worklog" 'Negative control' "$ROOT/bin/mini-task.sh" verify "$mt_r2/p1/mini-tasks/MT-001.md"
awk '/GREEN result:/ { print; print "- **Negative control:** N/A"; next } { print }' "$mt_res_dir/MT-001.md" | grep -v 'Negative control:\*\* removed' >"$mt_r2/p1/mini-tasks/MT-001.md"
assert_failure_output "mini-task verify rejects Negative control N/A on a P1 worklog" 'Negative control' "$ROOT/bin/mini-task.sh" verify "$mt_r2/p1/mini-tasks/MT-001.md"

assert_failure_output "experience-log budget --strict fails an over-budget reference" 'FAIL budget: references/' \
  env DEV_WORKFLOW_MAX_REF_LINES=5 "$ROOT/bin/experience-log.sh" budget --strict
assert_success "experience-log budget (non-strict) only warns on an over-budget reference" \
  env DEV_WORKFLOW_MAX_REF_LINES=5 "$ROOT/bin/experience-log.sh" budget

# Review fixes: mini-task findings clauses, directory-prefix ownership, commit -a parsing.
MT_FIX="$(mktemp -d)"
sed 's/- \*\*Review findings:\*\* none/- **Review findings:** no OPEN P0; P1 remains open/' \
  "$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md" >"$MT_FIX/MT-001.md"
assert_failure_output "mini-task verify checks every clause after a leading 'no OPEN'" \
  'unresolved OPEN' "$ROOT/bin/mini-task.sh" verify "$MT_FIX/MT-001.md"
rm -f "$MT_FIX"/*.md
cp "$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md" "$MT_FIX/MT-001.md"
sed -e 's/MT-001/MT-009/g' -e 's#- \*\*Owned files:\*\* .*#- **Owned files:** src/#' \
  "$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md" >"$MT_FIX/MT-009.md"
assert_failure_output "mini-task verify-dir flags same-wave dir/file ownership overlap" \
  'ownership conflict.*overlaps' "$ROOT/bin/mini-task.sh" verify-dir "$MT_FIX"
rm -rf "$MT_FIX"

(
  eval "$(sed -n '/^_extract_git_info()/,/^}/p' "$ROOT/bin/hook-guard.sh")"
  chk() { [[ "$(_extract_git_info "$1" | awk -F'\t' '{print $3}')" == "$2" ]]; }
  chk 'git commit -am "fix all"' 1 && chk 'git -C /tmp commit --all' 1 &&
    chk 'echo "git commit -a" && git commit -m y' 0 && chk 'ls -la && git commit' 0 &&
    chk 'git commit -m "-a"' 0 && chk 'git commit -ma' 0
  chained="$(_extract_git_info 'git commit -m x && git push origin main')"
  [[ "$(printf '%s' "$chained" | awk -F'\t' '{print $1":"$4}')" == "1:1" ]]
) && ok "hook-guard reads -a/--all and tracks both commit+push in chained commands" \
  || bad "hook-guard reads -a/--all and tracks both commit+push in chained commands"

assert_failure_output "clean-worklog rejects '..' path traversal" 'invalid Ticket_ID' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/clean-worklog.sh" ".." --project myproj --force --purge
assert_failure_output "clean-worklog rejects '../domain-knowledge' path traversal" 'invalid Ticket_ID' \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/clean-worklog.sh" "../domain-knowledge" --project myproj --force --purge
assert_failure_output "experience-log budget fails an over-budget agent" 'FAIL budget: agents/' \
  env DEV_WORKFLOW_MAX_AGENT_LINES=5 "$ROOT/bin/experience-log.sh" budget

MT_P2="$(mktemp -d)"
sed 's/- \*\*Review findings:\*\* none/- **Review findings:** P2: open nit/' \
  "$git_proj/worklogs/MT-TEST/mini-tasks/MT-001.md" >"$MT_P2/MT-001.md"
assert_success "mini-task verify allows P2 open nit without blocking handoff" \
  "$ROOT/bin/mini-task.sh" verify "$MT_P2/MT-001.md"
rm -rf "$MT_P2"

EXP_AR="$(mktemp -d)"
DEV_WORKFLOW_EXPERIENCE_DIR="$EXP_AR" "$ROOT/bin/experience-log.sh" record --kind fix_loop --project demo --ticket T-1 --pattern p --gap g1
DEV_WORKFLOW_EXPERIENCE_DIR="$EXP_AR" "$ROOT/bin/experience-log.sh" record --kind gate_fail --project demo --ticket T-2 --pattern p --gap g2
DEV_WORKFLOW_EXPERIENCE_DIR="$EXP_AR" "$ROOT/bin/experience-log.sh" record --kind evolve_applied --project plugin --pattern evolve --gap "tighten rule"
DEV_WORKFLOW_EXPERIENCE_DIR="$EXP_AR" "$ROOT/bin/experience-log.sh" record --kind ticket_done --project demo --ticket T-3 --pattern done --gap ok
DEV_WORKFLOW_EXPERIENCE_DIR="$EXP_AR" "$ROOT/bin/experience-log.sh" record --kind ticket_done --project demo --ticket T-4 --pattern done --gap ok
assert_output "experience-log anti-regression reports OK when friction drops" \
  '"before_tickets":2,"before_friction":2,"after_tickets":2,"after_friction":0,"status":"OK"' \
  env DEV_WORKFLOW_EXPERIENCE_DIR="$EXP_AR" "$ROOT/bin/experience-log.sh" anti-regression --window 2 --json
rm -rf "$EXP_AR"

assert_success "mini-task peers registers Wave peer into shared-context.md" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/mini-task.sh" peers MT-TEST --project myproj --wave 1 --entry "MT-001|conv-1|builder|src/a.ts"
grep -qF -- "- Wave 1 | MT-001|conv-1|builder|src/a.ts" "$git_proj/worklogs/MT-TEST/shared-context.md" \
  && ok "mini-task peers wrote Active Wave Peers entry" || bad "mini-task peers wrote Active Wave Peers entry"
assert_success "mini-task peers --clear removes Wave peer entries" \
  env DEV_WORKFLOW_WORKSPACES_ROOT="$tmp_root/ext-root" "$ROOT/bin/mini-task.sh" peers MT-TEST --project myproj --clear
! grep -qF -- "- Wave 1 | MT-001|conv-1|builder|src/a.ts" "$git_proj/worklogs/MT-TEST/shared-context.md" \
  && ok "mini-task peers --clear cleaned Active Wave Peers" || bad "mini-task peers --clear cleaned Active Wave Peers"

# --- Codebase review regressions (R1-R13) ---
RV="$(mktemp -d)"
RVW="$RV/ws/demo/worklogs/AB-1"
mkdir -p "$RVW" "$RV/ws/demo/domain-knowledge" "$RV/repo"
git -C "$RV/repo" init -q
git -C "$RV/repo" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i
git -C "$RV/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$RV/repo" >"$RV/ws/demo/PROJECT.md"
rv() { env DEV_WORKFLOW_WORKSPACES_ROOT="$RV/ws" DEV_WORKFLOW_TELEMETRY=0 "$@"; }
rv_gate() { rv "$CHECK" AB-1 --project demo "$@" 2>/dev/null || true; }
has() { grep -qE "$2" <<<"$1"; }
printf -- '- **Risk:** ☑ P1\n- **Type:** ☑ Bug\n' >"$RVW/INDEX.md"
printf -- '- **Touches UI?** ☐ Yes ☑ No\n- **Touches DB/Schema?** ☑ Yes ☐ No\n- **Type:** ☑ Bug\n- **Risk:** ☑ P1\n' >"$RVW/02-spec.md"
out="$(rv_gate --min G1)"
has "$out" 'UI' && bad "R1 ticked DB=Yes is not treated as a UI ticket" || ok "R1 ticked DB=Yes is not treated as a UI ticket"
printf '| claim_id | Type | Match? | Decision (verbatim) |\n|---|---|---|---|\n| C-01 | Bug | ☑ MATCH ☐ NO ☐ UNCLEAR | |\n' >"$RVW/03-clarify-report.md"
out="$(rv_gate --min G2)"
has "$out" 'G2 FAIL' && bad "R2 ticked MATCH needs no Decision" || ok "R2 ticked MATCH needs no Decision"
sed -i.bak 's/☑ MATCH ☐ NO/☐ MATCH ☑ NO/' "$RVW/03-clarify-report.md"
out="$(rv_gate --min G2)"
has "$out" 'G2 FAIL' && ok "R2 ticked NO without Decision still fails" || bad "R2 ticked NO without Decision still fails"
printf '<testsuite tests="3">\n<testcase name="a"/>\n<testcase name="b"/>\n<testcase name="c"><skipped/></testcase>\n</testsuite>\n' >"$RVW/j.xml"
printf '| Commit SHA | %s |\n| JUnit | j.xml |\n' "$(git -C "$RV/repo" rev-parse HEAD)" >"$RVW/06b-test-evidence.md"
out="$(rv_gate --min G8 --strict)"
has "$out" 'all testcases skipped' && bad "R3 junit with passing self-closing cases is not all-skipped" || ok "R3 junit with passing self-closing cases is not all-skipped"
printf '<testsuite tests="2"><testcase name="a"><skipped/></testcase><testcase name="b"><skipped message="x"/></testcase></testsuite>\n' >"$RVW/j.xml"
out="$(rv_gate --min G8 --strict)"
has "$out" 'all testcases skipped' && ok "R3 junit with only skipped cases still fails" || bad "R3 junit with only skipped cases still fails"
rv_commit() {
  printf '%s\n' "$1" >"$RV/repo/m.py"
  git -C "$RV/repo" add m.py
  git -C "$RV/repo" -c user.email=a@b -c user.name=a commit -qm m
  printf '| Commit SHA | %s |\n' "$(git -C "$RV/repo" rev-parse HEAD)" >"$RVW/06b-test-evidence.md"
  rv_gate --min G8 --strict
}
out="$(rv_commit 'model.fit(x)')"
has "$out" 'focused test' && bad "R4 model.fit() is not a focused test" || ok "R4 model.fit() is not a focused test"
out="$(rv_commit "k = 'AIza$(printf 'a%.0s' {1..35})'")"
has "$out" 'secret' && ok "R4 strict commit scan uses the shared secret patterns" || bad "R4 strict commit scan uses the shared secret patterns"

printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | P1 | 500 | OPEN |\n' >"$RVW/06-review-qa.md"
rv_hook() {
  printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "$RV/repo" "$1" |
    rv "$ROOT/bin/hook-guard.sh"
}
BS='\'
has "$(rv_hook 'git commit -m x\ngit push')" 'gate G8' && ok "R5 push on a later line is gated" || bad "R5 push on a later line is gated"
has "$(rv_hook 'echo \"a\ngit commit b\"')" '"ask"' && bad "R6 quoted multi-line text is not a commit" || ok "R6 quoted multi-line text is not a commit"
has "$(rv_hook "cat > f <<EOF\ndon't\ngit push\nEOF\ngit status")" '"ask"' && bad "R6 heredoc body is not executed" || ok "R6 heredoc body is not executed"
has "$(rv_hook "cat > f <<EOF\ndon't\nEOF\ngit commit -m y")" '"ask"' && ok "R6 commit after a heredoc is still gated" || bad "R6 commit after a heredoc is still gated"
has "$(rv_hook "git add . ${BS}u0026${BS}u0026 git commit -m x")" '"ask"' && ok "R7 unicode-escaped && is decoded" || bad "R7 unicode-escaped && is decoded"
sed -i.bak 's/| P1 |/| **P1** (crash) |/' "$RVW/06-review-qa.md"
has "$(rv_hook 'git commit -m x')" '"ask"' && ok "R8 hook counts bold/annotated Sev" || bad "R8 hook counts bold/annotated Sev"
has "$(rv_gate --min G7)" 'still OPEN' && ok "R8 G7 counts bold/annotated Sev" || bad "R8 G7 counts bold/annotated Sev"

assert_failure_output "R9 diff-hygiene errors on an unresolvable range" 'ERROR' \
  "$ROOT/bin/diff-hygiene.sh" --repo "$RV/repo" --range nope..HEAD

mkdir -p "$RV/ws/My_App/worklogs"; echo '# P' >"$RV/ws/My_App/PROJECT.md"
rv "$ROOT/bin/worklog-init.sh" CD-2 --project My_App >/dev/null 2>&1 || true
[[ -d "$RV/ws/My_App/worklogs/CD-2" ]] && ok "R10 worklog-init keeps an existing project dir name" || bad "R10 worklog-init keeps an existing project dir name"
assert_failure_output "R11 worklog-init rejects '.' ticket" 'invalid Ticket_ID' \
  rv "$ROOT/bin/worklog-init.sh" . --project demo
assert_failure_output "R11 clean-worklog rejects the .archive dir" 'invalid Ticket_ID' \
  rv "$ROOT/bin/clean-worklog.sh" .archive --project demo --force

mkdir -p "$RV/home/.claude/plugins"
cp -R "$ROOT/uninstall.sh" "$ROOT/install.sh" "$RV/home/.claude/plugins/"
mkdir "$RV/home/.claude/plugins/dev-workflow"
cp "$ROOT/uninstall.sh" "$RV/home/.claude/plugins/dev-workflow/"
HOME="$RV/home" bash "$RV/home/.claude/plugins/dev-workflow/uninstall.sh" >/dev/null 2>&1 || true
[[ -f "$RV/home/.claude/plugins/dev-workflow/uninstall.sh" ]] && ok "R12 uninstall never deletes its own clone" || bad "R12 uninstall never deletes its own clone"

assert_failure_output "R13 mini-task init explains a missing worklog" 'worklog not found' \
  rv "$ROOT/bin/mini-task.sh" init NOPE-1 --project demo
rm -rf "$RV"

(
  eval "$(sed -n '/^_extract_git_info()/,/^}/p' "$ROOT/bin/hook-guard.sh")"
  for c in '(cd x && git push)' 'if true; then git push; fi' '! git push' 'for r in a; do git push; done' 'x=$(git push)'; do
    [[ "$(_extract_git_info "$c" | awk -F'\t' '{print $4}')" == "1" ]] || exit 1
  done
  [[ "$(_extract_git_info '{ git commit -m a; }' | awk -F'\t' '{print $1}')" == "1" ]] &&
    [[ -z "$(_extract_git_info 'echo "(git push)"')" ]]
) && ok "R15 hook-guard sees git inside subshells and compound statements" \
  || bad "R15 hook-guard sees git inside subshells and compound statements"

(
  eval "$(sed -n '/^_extract_git_info()/,/^}/p' "$ROOT/bin/hook-guard.sh")"
  f() { _extract_git_info "$1" | awk -F'\t' -v n="$2" '{print $n}'; }
  [[ "$(f $'bash <<\'EOF\'\necho don\'t\nEOF\ngit push' 4)" == 1 ]] &&
    [[ "$(f $'bash <<EOF\ngit push\nEOF' 4)" == 1 ]] &&
    [[ -z "$(_extract_git_info $'cat <<EOF\n\tEOF\ngit push\nEOF')" ]]
) && ok "R16 heredoc bodies keep their own quote state; only <<- strips tabs" \
  || bad "R16 heredoc bodies keep their own quote state; only <<- strips tabs"
(
  eval "$(sed -n '/^_extract_git_info()/,/^}/p' "$ROOT/bin/hook-guard.sh")"
  f() { _extract_git_info "$1" | awk -F'\t' -v n="$2" '{print $n}'; }
  [[ "$(f 'cd /a && git commit -m x' 2)" == /a ]] &&
    [[ "$(f 'cd /a; cd b && git -C c push' 5)" == /a/b/c ]] &&
    [[ "$(f '(cd /a && ls); git commit -m x' 2)" == "" ]] &&
    [[ "$(f '(cd /a && git push)' 5)" == /a ]] &&
    [[ "$(f 'R=$(cd /a && pwd); git commit -m x' 2)" == "" ]]
) && ok "R17 hook-guard follows cd to the repo git runs in" \
  || bad "R17 hook-guard follows cd to the repo git runs in"

LP="$(mktemp -d)"
mkdir -p "$LP/.claude/plugins/dev-workflow"
cp -R "$ROOT/install.sh" "$ROOT/plugin.json" "$ROOT/bin" "$ROOT/skills" "$ROOT/references" "$ROOT/templates" "$ROOT/agents" "$LP/.claude/plugins/dev-workflow/"
HOME="$LP" bash "$LP/.claude/plugins/dev-workflow/install.sh" >/dev/null 2>&1 || true
[[ -L "$LP/.claude/skills/dev-workflow-plugin" && ! -e "$LP/.claude/plugins/dev-workflow/dev-workflow" ]] \
  && ok "R12 install does not self-link a clone inside a host dir" || bad "R12 install does not self-link a clone inside a host dir"
rm -rf "$LP"

D1R="$(mktemp -d)"
mkdir -p "$D1R/workspaces/demo/worklogs"
cp -R "$FIXTURES/workspaces/demo/PROJECT.md" "$FIXTURES/workspaces/demo/domain-knowledge" "$D1R/workspaces/demo/"
mkdir "$D1R/workspaces/demo/worklogs/AB-9"
printf '## Code review findings\n| ID | Evidence | Sev | Status |\n|---|---|---|---|\n| R1 | a \\| b | P1 | OPEN |\n' >"$D1R/workspaces/demo/worklogs/AB-9/06-review-qa.md"
out="$(DEV_WORKFLOW_WORKSPACES_ROOT="$D1R/workspaces" DEV_WORKFLOW_TELEMETRY=0 "$CHECK" AB-9 --project demo --min G7 2>/dev/null || true)"
grep -q 'finding(s) still OPEN' <<<"$out" || bad "D1 escaped pipe does not shift table columns"
grep -q 'finding(s) still OPEN' <<<"$out" && ok "D1 escaped pipe does not shift table columns"
rm -rf "$D1R"
(
  eval "$(sed -n '/^low_signal_text()/,/^}/p' "$CHECK")"
  ! low_signal_text "test in staging for 24h" && ! low_signal_text "foo service dashboard query" &&
    low_signal_text "test" && low_signal_text "abc abc abc" && low_signal_text "TBD later"
) && ok "D2 real text starting with test/foo is not a placeholder" || bad "D2 real text starting with test/foo is not a placeholder"
(
  eval "$(sed -n '/^_extract_git_info()/,/^}/p' "$ROOT/bin/hook-guard.sh")"
  f() { _extract_git_info "$1" | awk -F'\t' -v n="$2" '{print $n}'; }
  for c in 'eval "git push"' 'echo o | xargs -n 1 git push' 'exec git push' 'env -i PATH=/bin git push' '((git push) )'; do
    [[ "$(f "$c" 4)" == 1 ]] || exit 1
  done
  [[ "$(f '(cd /a && (cd b && ls) && git push)' 5)" == /a ]] && [[ "$(f '(cd /a); git push' 5)" == "" ]]
) && ok "D3 hook-guard follows eval/xargs/exec/env flags and nested subshells" || bad "D3 hook-guard follows eval/xargs/exec/env flags and nested subshells"
(
  eval "$(sed -n '/^_extract_git_info()/,/^}/p' "$ROOT/bin/hook-guard.sh")"
  f() { _extract_git_info "$1" | awk -F'\t' -v n="$2" '{print $n}'; }
  [[ "$(f $'bash <<EOF\ncd /a\nEOF\ngit push' 5)" == "" ]] &&
    [[ "$(f 'cd /a && bash -c "git push" && cd /b' 5)" == /a ]] &&
    [[ "$(f 'bash -c "git push" && cd /b' 5)" == "" ]]
) && ok "D5 child-shell cd does not leak and inherits the caller's cd" || bad "D5 child-shell cd does not leak and inherits the caller's cd"
BIG="$(mktemp)"
{ printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"echo '; head -c 200000 /dev/zero | tr '\0' x; printf '"}}'; } >"$BIG"
SECONDS=0
"$ROOT/bin/hook-guard.sh" <"$BIG" >/dev/null
[[ "$SECONDS" -le 5 ]] && ok "D4 hook-guard skips parsing large commands without git" || bad "D4 hook-guard skips parsing large commands without git"
rm -f "$BIG"

# Large inputs: "printf | grep -q" under pipefail reports no match once grep exits early.
LG="$(mktemp -d)"
LGW="$LG/ws/demo/worklogs/AB-1"
mkdir -p "$LGW" "$LG/repo"
git -C "$LG/repo" init -q
git -C "$LG/repo" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i
git -C "$LG/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$LG/repo" >"$LG/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$LGW/INDEX.md"
{ printf 'k = "AKIA%s"\n' ABCDEFGHIJKLMNOP; seq 1 60000; } >"$LG/repo/big.txt"
git -C "$LG/repo" add big.txt
lg() { env DEV_WORKFLOW_WORKSPACES_ROOT="$LG/ws" DEV_WORKFLOW_TELEMETRY=0 "$@"; }
out="$(printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"git commit -m x"}}' "$LG/repo" | lg "$ROOT/bin/hook-guard.sh")"
[[ "$out" == *"secret"* ]] && ok "R18 secret early in a large staged diff is reported" || bad "R18 secret early in a large staged diff is reported"
git -C "$LG/repo" -c user.email=a@b -c user.name=a commit -qm big
printf '| Commit SHA | %s |\n' "$(git -C "$LG/repo" rev-parse HEAD)" >"$LGW/06b-test-evidence.md"
out="$(lg "$CHECK" AB-1 --project demo --min G8 --strict 2>/dev/null || true)"
[[ "$out" == *"secret/private key"* ]] && ok "R18 strict gate reports a secret early in a large commit" || bad "R18 strict gate reports a secret early in a large commit"
{ printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"git push; echo ' "$LG/repo"; head -c 600000 /dev/zero | tr '\0' x; printf '"}}'; } >"$LG/p.json"
SECONDS=0
out="$(lg "$ROOT/bin/hook-guard.sh" <"$LG/p.json")"
[[ "$SECONDS" -le 8 && "$out" == *hookSpecificOutput*"gate G8"* ]] && ok "D4 a 600 KB git command is still gated, in time" || bad "D4 a 600 KB git command is still gated, in time"
rm -rf "$LG"

# --- Independent review findings (P0-1, P1-1..4, P2-1..4) ---
IR="$(mktemp -d)"
IRW="$IR/ws/demo/worklogs/AB-1"
mkdir -p "$IRW/mini-tasks" "$IR/repo" "$IR/home/.cursor/skills/dev-workflow"
git -C "$IR/repo" init -q
git -C "$IR/repo" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i
git -C "$IR/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$IR/repo" >"$IR/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$IRW/INDEX.md"
cp -R "$ROOT/install.sh" "$ROOT/plugin.json" "$ROOT/bin" "$ROOT/skills" "$ROOT/references" "$ROOT/templates" "$ROOT/agents" "$IR/home/.cursor/skills/dev-workflow/"
HOME="$IR/home" bash "$IR/home/.cursor/skills/dev-workflow/install.sh" --cursor >/dev/null 2>&1 || true
[[ -f "$IR/home/.cursor/skills/dev-workflow/install.sh" ]] && ok "P0-1 cursor install keeps a clone in its skills dir" || bad "P0-1 cursor install keeps a clone in its skills dir"

ir() { env DEV_WORKFLOW_WORKSPACES_ROOT="$IR/ws" DEV_WORKFLOW_TELEMETRY=0 "$@"; }
ir_hook() { printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "${2:-$IR/repo}" "$1" | ir "$ROOT/bin/hook-guard.sh"; }
printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | P1 | 500 | OPEN |\n' >"$IRW/06-review-qa.md"
ir_all() { # name, commands...
  local name="$1" c; shift
  for c in "$@"; do [[ "$(ir_hook "$c")" == *'"ask"'* ]] || { bad "$name: $c"; return; }; done
  ok "$name"
}
ir_all "P1-1 quoted names and piped heredocs are gated" "g''it commit -m x" 'g\\it commit -m x' \
  "cat <<'EOF' | bash\ngit commit -m x\nEOF" 'source /dev/stdin <<EOF\ngit commit -m x\nEOF'
ir_all "P2-2 ANSI-C quote does not hide the next line" "echo \$'it\\\\'s'\ngit commit -m x"
ir_all "P2-3 flags, redirects, case and & forms are gated" 'bash -e -c \"git commit\"' 'sudo -u me git commit' \
  '>log git commit' 'true & git commit -m x' 'case a in a) git commit;; esac'
for sev in 'P1 — IDOR' 'P1:' 'P1 - authz' '🔴 P1'; do
  printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | %s | x | OPEN |\n' "$sev" >"$IRW/06-review-qa.md"
  out="$(ir "$CHECK" AB-1 --project demo --min G7 2>/dev/null || true)"
  [[ "$out" == *"still OPEN"* && "$(ir_hook 'git commit -m x')" == *'"ask"'* ]] && ok "P1-2 Sev '$sev' counts" || bad "P1-2 Sev '$sev' counts"
done
rm "$IRW/06-review-qa.md"
printf 'k = "AKIA%s"\n' ABCDEFGHIJKLMNOP >"$IR/repo/s.txt"
git -C "$IR/repo" add s.txt
git -C "$IR/repo" config color.ui always
[[ "$(ir_hook 'git commit -m x')" == *secret* ]] && ok "P1-3 hook secret scan ignores color config" || bad "P1-3 hook secret scan ignores color config"
assert_failure_output "P1-3 diff-hygiene ignores color config" 'secret' "$ROOT/bin/diff-hygiene.sh" --repo "$IR/repo" --staged
big="$(head -c 101000 /dev/zero | tr '\0' x)"
[[ "$(ir_hook "git -C \\\"$IR/repo\\\" commit -m x # $big" /)" == *secret* ]] && ok "P2-1 large command keeps -C" || bad "P2-1 large command keeps -C"
printf '++ AKIA%s\n' ABCDEFGHIJKLMNOP >"$IR/repo/s.txt"
git -C "$IR/repo" add s.txt
[[ "$(ir_hook 'git commit -m x')" == *secret* ]] && ok "P2-4 content starting with + is scanned" || bad "P2-4 content starting with + is scanned"
# A fake find that writes twice with a pause: "find | grep -q" would SIGPIPE it every time.
: >"$IRW/mini-tasks/MT-1.md"
mkdir "$IR/bin"
printf '#!/bin/sh\necho a.md\nsleep 0.2\necho b.md\n' >"$IR/bin/find"
chmod +x "$IR/bin/find"
printf '## Coverage map\n' >"$IRW/05-impl-log.md"
out="$(ir env PATH="$IR/bin:$PATH" "$CHECK" AB-1 --project demo --min G6 2>/dev/null || true)"
[[ "$out" == *"mini-tasks verification failed"* ]] && ok "P1-4 G6 verifies mini-tasks even when find is slow" || bad "P1-4 G6 verifies mini-tasks even when find is slow"
rm -rf "$IR"

# --- Second independent review (N1-N4, P1-2 rest, P2) ---
NR2="$(mktemp -d)"
NW="$NR2/ws/demo/worklogs/AB-1"
mkdir -p "$NW" "$NR2/repo" "$NR2/home/.claude/plugins/dev-workflow" "$NR2/home/.claude/skills/dev-workflow-plugin" "$NR2/home/.codex/plugins/dev-workflow"
git -C "$NR2/repo" init -q
git -C "$NR2/repo" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i
git -C "$NR2/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$NR2/repo" >"$NR2/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$NW/INDEX.md"
n2() { env DEV_WORKFLOW_WORKSPACES_ROOT="$NR2/ws" DEV_WORKFLOW_TELEMETRY=0 "$@"; }
n2_hook() { printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "$NR2/repo" "$1" | n2 "$ROOT/bin/hook-guard.sh"; }
printf 'caf\351\n' >"$NR2/repo/a.txt"
printf 'k = "AKIA%s"\n' ABCDEFGHIJKLMNOP >"$NR2/repo/s.txt"
git -C "$NR2/repo" add a.txt s.txt
[[ "$(LC_ALL=en_US.UTF-8 n2_hook 'git commit -m x' 2>/dev/null)" == *secret* ]] && ok "N1 invalid UTF-8 does not silence the hook secret scan" || bad "N1 invalid UTF-8 does not silence the hook secret scan"
assert_failure_output "N2 diff-hygiene finds a secret beside invalid UTF-8" 'FAIL \[secret\] s.txt' \
  env LC_ALL=C.UTF-8 "$ROOT/bin/diff-hygiene.sh" --repo "$NR2/repo" --staged
git -C "$NR2/repo" rm -qf --cached a.txt s.txt
for d in .claude/plugins/dev-workflow .claude/skills/dev-workflow-plugin .codex/plugins/dev-workflow; do echo keep >"$NR2/home/$d/work.txt"; done
HOME="$NR2/home" bash "$ROOT/uninstall.sh" --claude >/dev/null 2>&1 || true
HOME="$NR2/home" bash "$ROOT/uninstall.sh" --codex >/dev/null 2>&1 || true
[[ -f "$NR2/home/.claude/plugins/dev-workflow/work.txt" && -f "$NR2/home/.claude/skills/dev-workflow-plugin/work.txt" && -f "$NR2/home/.codex/plugins/dev-workflow/work.txt" ]] \
  && ok "N3 uninstall keeps real directories it did not create" || bad "N3 uninstall keeps real directories it did not create"
printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n' >"$NW/06-review-qa.md"
for sev in '(P1)' 'P0/P1' 'P0 / P1'; do
  printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | %s | x | OPEN |\n' "$sev" >"$NW/06-review-qa.md"
  [[ "$(n2_hook 'git commit -m x')" == *'"ask"'* ]] && ok "P1-2 Sev '$sev' counts" || bad "P1-2 Sev '$sev' counts"
done
n2_all() {
  local name="$1" c; shift
  for c in "$@"; do [[ "$(n2_hook "$c")" == *'"ask"'* ]] || { bad "$name: $c"; return; }; done
  ok "$name"
}
n2_all "P2 more shell forms are gated" 'bash -euo pipefail -c \"git commit\"' 'sudo -E git commit' 'sudo -n git commit' \
  'case a in b) ls;; a) git commit;; esac' 'case a in\na) git commit;;\nesac' '&>log git commit' 'GIT commit' "bash -c \$'git commit'"
rm "$NW/06-review-qa.md"
printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | P1 | x | OPEN |\n' >"$NW/06-review-qa.md"
[[ "$(cd / && printf '{"hook_event_name":"x","cwd":"/","tool_input":{"command":"env -C %s git commit"}}' "$NR2/repo" | n2 "$ROOT/bin/hook-guard.sh")" == *'"ask"'* ]] \
  && ok "P2 env -C selects the repo" || bad "P2 env -C selects the repo"
big="$(head -c 101000 /dev/zero | tr '\0' x)"
n2_all "P2 large command: -C of another git call does not move the commit" "git -C /tmp status; git commit -m x # $big"
out="$(printf '{"hook_event_name":"x","cwd":"%s","tool_input":{"command":"git push"}}' "$NR2/repo" | n2 env DEV_WORKFLOW_HOOK_GATE_SECONDS=0 "$ROOT/bin/hook-guard.sh")"
[[ "$out" == *'in time'* ]] && ok "N4 push guard asks when the gate cannot finish in time" || bad "N4 push guard asks when the gate cannot finish in time"
printf 'baseline_miss_spec=4\npilot_miss_spec=1\nbaseline_reopen=4\npilot_reopen=1\nbaseline_escape=4\npilot_escape=08\ngate_blocks=1\ntickets_completed=010\n' >"$NR2/PILOT.md"
assert_failure_output "P2 pilot-score reads leading zeros as decimal" 'FAIL: escape' "$ROOT/bin/pilot-score.sh" "$NR2/PILOT.md"
n2e() { env DEV_WORKFLOW_EXPERIENCE_DIR="$NR2/exp" "$ROOT/bin/experience-log.sh" "$@"; }
n2e record --kind ticket_done --ticket T-1 --pattern d
n2e record --kind evolve_applied --pattern evolve
n2e record --kind fix_loop --ticket T-2 --pattern p
assert_output "P2 friction rising from zero is a regression risk" 'REGRESSION_RISK' n2e anti-regression --window 1
rm -rf "$NR2"

# --- Third review P2 follow-ups ---
P3="$(mktemp -d)"
P3W="$P3/ws/demo/worklogs/AB-1"
mkdir -p "$P3W" "$P3/repo" "$P3/home/.claude/plugins/dev-workflow"
git -C "$P3/repo" init -q
git -C "$P3/repo" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i
git -C "$P3/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$P3/repo" >"$P3/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$P3W/INDEX.md"
printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | P1 | x | OPEN |\n' >"$P3W/06-review-qa.md"
p3_hook() { printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "${2:-$P3/repo}" "$1" | env DEV_WORKFLOW_WORKSPACES_ROOT="$P3/ws" DEV_WORKFLOW_TELEMETRY=0 "$ROOT/bin/hook-guard.sh" 2>/dev/null; }
printf 'k="AKIA%s" # caf\351\n' ABCDEFGHIJKLMNOP >"$P3/repo/u.txt"
assert_failure_output "P2 untracked non-UTF-8 file is still secret-scanned" 'FAIL \[secret\]' \
  env LC_ALL=en_US.UTF-8 "$ROOT/bin/diff-hygiene.sh" --repo "$P3/repo"
rm "$P3/repo/u.txt"
[[ "$(LC_ALL=en_US.UTF-8 p3_hook "$(printf 'echo caf\351; git commit -m x')")" == *'"ask"'* ]] && ok "P2 invalid byte in the payload does not skip the guard" || bad "P2 invalid byte in the payload does not skip the guard"
big="$(head -c 101000 /dev/zero | tr '\0' x)"
[[ "$(p3_hook "git -C $P3/repo -c a.b=c commit -m x # $big" /)" == *'"ask"'* ]] && ok "P2 large command allows options after -C" || bad "P2 large command allows options after -C"
[[ "$(p3_hook 'bash run.sh -c \"git commit\"')" != *'"ask"'* ]] && ok "P2 -c after a script name belongs to the script" || bad "P2 -c after a script name belongs to the script"
(
  eval "$(sed -n '/^_extract_git_info()/,/^}/p' "$ROOT/bin/hook-guard.sh")"
  f() { _extract_git_info "$1" | awk -F'\t' '{print $2}'; }
  [[ "$(f 'cd /a && env -C b git commit')" == /a/b && "$(f 'sudo -p pw git commit; true')" == "" ]] &&
    [[ -n "$(_extract_git_info 'sudo -p pw git commit')" ]]
) && ok "P2 env -C is relative to cd; sudo -p takes a value" || bad "P2 env -C is relative to cd; sudo -p takes a value"
HOME="$P3/home" bash "$ROOT/uninstall.sh" --claude >/dev/null 2>&1 || true
[[ ! -e "$P3/home/.claude/plugins/dev-workflow" ]] && ok "P2 an empty leftover directory is removed" || bad "P2 an empty leftover directory is removed"
rm -rf "$P3"

# --- Fourth review P2 follow-ups ---
P4="$(mktemp -d)"
P4W="$P4/ws/demo/worklogs/AB-1"
P4R="$P4/sp -ace"
mkdir -p "$P4W" "$P4R"
git -C "$P4R" init -q
git -C "$P4R" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i
git -C "$P4R" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$P4R" >"$P4/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$P4W/INDEX.md"
printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | P1 | x | OPEN |\n' >"$P4W/06-review-qa.md"
p4_hook() { printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "${2:-/}" "$1" | env DEV_WORKFLOW_WORKSPACES_ROOT="$P4/ws" DEV_WORKFLOW_TELEMETRY=0 "$ROOT/bin/hook-guard.sh" 2>/dev/null; }
big="$(head -c 101000 /dev/zero | tr '\0' x)"
[[ "$(p4_hook "git -C \\\"$P4R\\\" --no-pager commit -m x # $big")" == *'"ask"'* ]] && ok "P2 large command: long option and spaced -C path" || bad "P2 large command: long option and spaced -C path"
[[ "$(LC_ALL=en_US.UTF-8 p4_hook "$(printf 'echo caf\351; git commit -m x # %s' "$big")" "$P4R")" == *'"ask"'* ]] && ok "P2 large command with invalid byte" || bad "P2 large command with invalid byte"
[[ "$(p4_hook 'bash --rcfile f -c \"git commit\"' "$P4R")" == *'"ask"'* ]] && ok "P2 --rcfile value is not the script name" || bad "P2 --rcfile value is not the script name"
rm -rf "$P4"

# --- Previously open items ---
O="$(mktemp -d)"
OW="$O/ws/demo/worklogs/AB-1"
mkdir -p "$OW" "$O/repo"
git -C "$O/repo" init -q
git -C "$O/repo" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i
git -C "$O/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$O/repo" >"$O/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$OW/INDEX.md"
printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | P1 | x | OPEN |\n' >"$OW/06-review-qa.md"
o_hook() { printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "${2:-$O/repo}" "$1" | env DEV_WORKFLOW_WORKSPACES_ROOT="$O/ws" DEV_WORKFLOW_TELEMETRY=0 "$ROOT/bin/hook-guard.sh"; }
o_all() {
  local name="$1" c; shift
  for c in "$@"; do [[ "$(o_hook "$c")" == *'"ask"'* ]] || { bad "$name: $c"; return; }; done
  ok "$name"
}
o_all "open: command substitution inside quotes is gated" 'echo \"$(git commit -m x)\"' 'x=\"a $(true && git commit -m x) b\"' 'echo \"`git commit -m x`\"'
o_all "open: text piped or here-stringed into a shell is gated" "echo 'git commit -m x' | bash" "printf 'git commit' | sh -s" "bash <<< 'git commit -m x'"
[[ "$(o_hook "echo '\$(git commit)'")$(o_hook "echo 'git commit' | grep git")" != *'"ask"'* ]] && ok "open: single-quoted and non-shell pipes stay quiet" || bad "open: single-quoted and non-shell pipes stay quiet"
big="$(head -c 101000 /dev/zero | tr '\0' x)"
[[ "$(o_hook "cd $O/repo && git commit -m x # $big" /)" == *'"ask"'* ]] && ok "open: large command follows cd" || bad "open: large command follows cd"
printf -- '- **Risk:** ☑ P1\n## Waivers\n- G7 | accepted risk for hotfix | alice lead | 2099-01-01\n' >"$OW/INDEX.md"
printf 'CONFIRM G3: AB-1 alice 2026-01-01\n' >>"$OW/INDEX.md"; : >"$OW/03b-human-confirm.md"
[[ "$(o_hook 'git commit -m x')" != *'unresolved P0/P1'* ]] && ok "open: hook honours a valid G7 waiver" || bad "open: hook honours a valid G7 waiver"
sed 's/2099-01-01/2000-01-01/' "$OW/INDEX.md" >"$OW/i" && mv "$OW/i" "$OW/INDEX.md"
[[ "$(o_hook 'git commit -m x')" == *'unresolved P0/P1'* ]] && ok "open: expired G7 waiver still asks" || bad "open: expired G7 waiver still asks"
rm "$OW/06-review-qa.md" "$OW/03b-human-confirm.md"
printf -- '- **Risk:** ☑ P0\n- **Type:** ☑ Refactor\n' >"$OW/INDEX.md"
: >"$O/repo/code.py"; git -C "$O/repo" add code.py
[[ "$(o_hook 'git commit -m x')" == *'CONFIRM G3'* ]] && ok "open: P0 Refactor still needs CONFIRM G3" || bad "open: P0 Refactor still needs CONFIRM G3"
grep -q 'not for P0' "$ROOT/references/risk.md" && grep -q 'not for P0' "$ROOT/references/stage-contract.md" && ok "open: docs agree Refactor shortcut is not for P0" || bad "open: docs agree Refactor shortcut is not for P0"
grep -q 'not for P0' "$ROOT/skills/spec/SKILL.md" && grep -q 'not for P0' "$ROOT/skills/start/SKILL.md" && grep -q 'not for P0' "$ROOT/references/ba-integrity.md" && ok "skills carry the Refactor P0 exception" || bad "skills carry the Refactor P0 exception"
if grep -h '^tools:' "$ROOT"/agents/*.md | grep -qE '\[|read_file|run_command'; then bad "plugin agents use Claude tool names"; else ok "plugin agents use Claude tool names"; fi
rm -rf "$O"

# --- Fifth review P2 follow-ups ---
Q="$(mktemp -d)"
QW="$Q/ws/demo/worklogs/AB-1"
mkdir -p "$QW" "$Q/repo"
git -C "$Q/repo" init -q && git -C "$Q/repo" -c user.email=a@b -c user.name=a commit -q --allow-empty -m i && git -C "$Q/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$Q/repo" >"$Q/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$QW/INDEX.md"
printf '## Code review findings\n| ID | Sev | Class | Status |\n|---|---|---|---|\n| R1 | P1 | x | OPEN |\n' >"$QW/06-review-qa.md"
q_hook() { printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "$Q/repo" "$1" | env DEV_WORKFLOW_WORKSPACES_ROOT="$Q/ws" DEV_WORKFLOW_TELEMETRY=0 "$ROOT/bin/hook-guard.sh"; }
[[ "$(q_hook 'echo \"$(echo \")\")\"; git commit -m x')" == *'"ask"'* ]] && ok "P2 quoted paren inside substitution" || bad "P2 quoted paren inside substitution"
big="$(head -c 101000 /dev/zero | tr '\0' x)"
[[ "$(q_hook "git commit -m x; cd /tmp # $big")" == *'"ask"'* && "$(q_hook "git commit -m 'note (cd /tmp first) $big'")" == *'"ask"'* ]] && ok "P2 large command: only a leading cd moves it" || bad "P2 large command: only a leading cd moves it"
[[ "$(q_hook "bash<<<'git commit -m x'")" == *'"ask"'* ]] && ok "P2 here-string without spaces" || bad "P2 here-string without spaces"
env DEV_WORKFLOW_WORKSPACES_ROOT="$Q/ws" "$ROOT/bin/worklog-init.sh" CD-9 --project demo --type Refactor --risk P0 >/dev/null 2>&1 || true
[[ -f "$Q/ws/demo/worklogs/CD-9/04-plan.md" && -f "$Q/ws/demo/worklogs/CD-9/03b-human-confirm.md" ]] && grep -q 'not for P0' "$ROOT/templates/INDEX.md" \
  && ok "P2 P0 Refactor gets the gate files" || bad "P2 P0 Refactor gets the gate files"
out="$(printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"cd %s && git commit -m x # %s","Cwd":"/"}}}' "$Q/repo" "$big" | env DEV_WORKFLOW_WORKSPACES_ROOT="$Q/ws" DEV_WORKFLOW_TELEMETRY=0 "$ROOT/bin/hook-guard.sh")"
[[ "$out" == *ask* ]] && ok "P2 large Antigravity command follows cd" || bad "P2 large Antigravity command follows cd"
rm -rf "$Q"

# --- Round 7: add-then-commit and pathspec commits are scanned ---
R7="$(mktemp -d)"
R7W="$R7/ws/demo/worklogs/AB-1"
mkdir -p "$R7W" "$R7/repo/src"
git -C "$R7/repo" init -q
printf 'a\n' >"$R7/repo/app.js"; printf 'a\n' >"$R7/repo/src/b.js"
git -C "$R7/repo" add . && git -C "$R7/repo" -c user.email=a@b -c user.name=a commit -qm i && git -C "$R7/repo" checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$R7/repo" >"$R7/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P2\n' >"$R7W/INDEX.md"
r7_hook() { printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_input":{"command":"%s"}}' "${2:-$R7/repo}" "$1" | env DEV_WORKFLOW_WORKSPACES_ROOT="$R7/ws" DEV_WORKFLOW_TELEMETRY=0 "$ROOT/bin/hook-guard.sh"; }
r7_ask() { local name="$1" c; shift; for c in "$@"; do [[ "$(r7_hook "$c")" == *secret* ]] || { bad "$name: $c"; return; }; done; ok "$name"; }
r7_quiet() { local name="$1" c; shift; for c in "$@"; do [[ "$(r7_hook "$c")" == '{}' ]] || { bad "$name: $c"; return; }; done; ok "$name"; }
key="AKIA""ABCDEFGHIJKLMNOP"
printf 'k=%s\n' "$key" >"$R7/repo/new.env.js"
r7_ask "R19 add of a new file then commit is scanned" 'git add -A && git commit -m x' 'git add . ; git commit -m x' \
  'git add new.env.js && git commit -m x' 'git add *.js && git commit -m x' 'git add $F && git commit -m x' "git -C $R7/repo add --all && git -C $R7/repo commit -m x"
r7_quiet "R19 untracked file outside the added paths stays quiet" 'git add src && git commit -m x' 'git add -u && git commit -m x' \
  'git add -n . && git commit -m x' 'git commit -m x' 'git commit -m new.env.js' 'git commit -m x 2>&1' 'git commit -am x'
[[ "$(r7_hook 'git add ../new.env.js && git commit -m x' "$R7/repo/src")" == *secret* ]] && ok "R19 add paths resolve from the command directory" || bad "R19 add paths resolve from the command directory"
rm "$R7/repo/new.env.js"; printf 'k=%s\n' "$key" >>"$R7/repo/app.js"
r7_ask "R20 modified tracked file committed by path or add is scanned" 'git add app.js && git commit -m x' 'git add -u && git commit -m x' \
  'git commit app.js -m x' 'git commit -m x -- app.js' 'git commit -qm x app.js' 'git commit -i app.js -m x'
r7_quiet "R20 other paths and message values stay quiet" 'git commit src/b.js -m x' 'git add src && git commit -m x' 'git commit -F app.js' 'git commit --trailer app.js -m x'
printf -- '- **Risk:** ☑ P1\n' >"$R7W/INDEX.md"
git -C "$R7/repo" checkout -q app.js; printf 'b\n' >>"$R7/repo/app.js"
[[ "$(r7_hook 'git add app.js && git commit -m x')" == *'CONFIRM G3'* && "$(r7_hook 'git commit app.js -m x')" == *'CONFIRM G3'* ]] \
  && ok "R19 code added in the same command needs CONFIRM G3" || bad "R19 code added in the same command needs CONFIRM G3"
env DEV_WORKFLOW_WORKSPACES_ROOT="$R7/ws" "$ROOT/bin/mini-task.sh" peers AB-1 --project demo --wave 1 --entry 'MT-1|a|builder|x' >/dev/null 2>"$R7/err"
env DEV_WORKFLOW_WORKSPACES_ROOT="$R7/ws" "$ROOT/bin/mini-task.sh" peers AB-1 --project demo --wave 1 --entry 'MT-1|a|builder|x' >/dev/null 2>>"$R7/err"
[[ ! -s "$R7/err" && "$(grep -c 'MT-1' "$R7W/shared-context.md")" == 1 ]] && ok "R21 peers entry registered once, no grep error" || bad "R21 peers entry registered once, no grep error"
printf -- '- **Risk:** ☑ P2\n' >"$R7W/INDEX.md"
git -C "$R7/repo" checkout -q app.js
printf '.env\n' >"$R7/repo/.git/info/exclude"; printf 'k=%s\n' "$key" >"$R7/repo/.env"
r7_ask "R22 force-added ignored file is scanned" 'git add -f .env && git commit -m x' 'git add --force . && git commit -m x'
r7_quiet "R22 ignored file without -f stays quiet" 'git add . && git commit -m x'
rm "$R7/repo/.env"
mkdir "$R7/repo/gen"; for i in $(seq 1 201); do : >"$R7/repo/gen/$i.md"; done; printf 'k=%s\n' "$key" >"$R7/repo/zz.js"
r7_ask "R23 secret after hundreds of new files is found" 'git add -A && git commit -m x'
printf -- '- **Risk:** ☑ P1\n' >"$R7W/INDEX.md"; printf 'x\n' >"$R7/repo/zz.js"
[[ "$(r7_hook 'git add -A && git commit -m x')" == *'CONFIRM G3'* ]] && ok "R23 code after hundreds of new files needs G3" || bad "R23 code after hundreds of new files needs G3"
rm -rf "$R7/repo/gen" "$R7/repo/zz.js"
mkdir "$R7/repo/docs"; printf 'n\n' >"$R7/repo/docs/notes.txt"
[[ "$(r7_hook 'git add notes.txt && git commit -m x' "$R7/repo/docs")" == '{}' ]] && ok "R24 docs added from a subdirectory stay quiet" || bad "R24 docs added from a subdirectory stay quiet"
rm -rf "$R7/repo/docs"
printf -- '- **Risk:** ☑ P2\n' >"$R7W/INDEX.md"
printf 'k=%s\n' "$key" >"$R7/repo/new.env.js"; printf 'new.env.js\n' >"$R7/list"
r7_ask "R25 pathspec-from-file and xargs adds are scanned" "git add --pathspec-from-file $R7/list && git commit -m x" "git add --pathspec-from-file=$R7/list && git commit -m x" 'echo new.env.js | xargs git add && git commit -m x'
rm "$R7/repo/new.env.js"; printf 'k=%s\n' "$key" >>"$R7/repo/app.js"
r7_ask "R25 commit pathspec-from-file is scanned" "git commit --pathspec-from-file=$R7/list -m x"
git -C "$R7/repo" checkout -q app.js
git init -q "$R7/other"; printf 'k=%s\n' "$key" >"$R7/other/s.js"
r7_quiet "R26 add in another repo does not affect this commit" "git -C $R7/other add -A && git commit -m x"
printf 'a\n' >"$R7/repo/a.md"; printf "it.skip('x')\n" >"$R7/repo/é.test.js"; git -C "$R7/repo" add a.md é.test.js
assert_failure_output "R27 diff-hygiene reads non-ASCII file names" 'skipped-test' "$ROOT/bin/diff-hygiene.sh" --repo "$R7/repo" --staged
bash -c 'source "$1"; slow() { sleep 37.91 | cat; }; dw_run_bounded 1 slow || true' _ "$ROOT/bin/lib/bounded.sh"
sleep 0.5
pgrep -f '^sleep 37\.91$' >/dev/null && { bad "R28 a timed-out pipeline leaves no process"; pkill -f '^sleep 37\.91$' || true; } || ok "R28 a timed-out pipeline leaves no process"
printf -- '- **Risk:** ☑ P2\n' >"$R7W/INDEX.md"
pad="$(head -c 101000 /dev/zero | tr '\0' x)"
printf 'k=%s\n' "$key" >"$R7/repo/.env"
r7_ask "R29 large command keeps add -f" "git add -f .env && git commit -m $pad"
rm "$R7/repo/.env"; git -C "$R7/repo" reset -q; git -C "$R7/repo" checkout -q app.js; printf 'k=%s\n' "$key" >>"$R7/repo/app.js"
r7_ask "R29 large command scans a committed path" "git commit app.js -m $pad"
r7_quiet "R29 large command without paths stays quiet" "git commit -m $pad"
git -C "$R7/repo" checkout -q app.js
git -C "$R7/repo" reset -q; printf 'k=%s\n' "$key" >"$R7/repo/.env"
r7_ask "R31 large command keeps -f after the path" "git add .env -f && git commit -m $pad" "git add .env --force && git commit -m $pad"
rm "$R7/repo/.env"; printf 'k=%s\n' "$key" >>"$R7/repo/app.js"
r7_quiet "R32 large command: a redirect is not a path" "git commit 2>&1 -m $pad"
git -C "$R7/repo" checkout -q app.js
printf -- '- **Risk:** ☑ P2\n' >"$R7W/INDEX.md"; git -C "$R7/repo" reset -q
printf 'k=%s\n' "$key" >"$R7/repo/new.js"
many="$(printf 'x %.0s' $(seq 1 60000))"
r7_ask "R36 many-token command still uses the bounded coarse scan" "git add -A && git commit -m x # $many"
heavy="$(printf 'x\\n%.0s' $(seq 1 60000))"; args="$(printf 'src %.0s' $(seq 1 35))"
r7_ask "R37 large command: quoted words around add and commit keep them" "cat <<EOF\\n${heavy}EOF\\necho \\\"start\\\" && ls $args && git add -A && git commit -m \\\"x\\\""
many_paths="$(printf 'src/f%s ' $(seq 1 1000))"; SECONDS=0
r7_ask "R38 a thousand add paths are still scanned" "git add $many_paths new.js && git commit -m x"
[[ "$SECONDS" -lt 12 ]] && ok "R38 many add paths finish well inside the hook timeout" || bad "R38 many add paths took ${SECONDS}s"
printf 'k=%s\n' "$key" >"$R7/repo/other.js"
r7_quiet "R39 many paths do not widen the scan to files left out" "git add $many_paths && git commit -m x" "git add -u $many_paths && git commit -m x"
rm "$R7/repo/new.js" "$R7/repo/other.js"
tl="$(bash -c 'eval "$(sed -n "/^_time_left()/,/^}/p" "$1")"; unset SECONDS; SECONDS=0; a=$(_time_left 8); SECONDS=17; b=$(_time_left 8); SECONDS=40; c=$(_time_left 8); echo "$a $b $c"' _ "$ROOT/bin/hook-guard.sh")"
[[ "$tl" == "8 3 1" ]] && ok "R30 bounded steps shrink to the hook budget" || bad "R30 bounded steps shrink to the hook budget: $tl"
git -C "$R7/repo" reset -q; printf 'k=%s\n' "$key" >>"$R7/repo/app.js"
r7_ask "R40 an exclude from one add does not hide a later add" "git add -A -- . ':!app.js' && git commit -m a && git add app.js && git commit -m b" "git add -A -- . ':(exclude)app.js'; git add app.js; git commit -m b"
git -C "$R7/repo" checkout -q app.js
git -C "$R7/repo" reset -q; printf 'k=%s\n' "$key" >>"$R7/repo/app.js"
for ex in ':/!app.js' ':(top,exclude)app.js' ':(glob,exclude)app.js' ':(icase,exclude)app.js'; do
  r7_ask "R41 exclude spelling $ex does not hide a later add" "git add -A -- . '$ex' && git commit -m a && git add app.js && git commit -m b"
done
git -C "$R7/repo" checkout -q app.js
printf 'k=%s\n' "$key" >"$R7/repo/new.js"
for shape in "git add $many_paths new.js ':!zz' && git commit -m x" "git add ':!zz'; git add new.js; $(printf 'git add f%s; ' $(seq 1 1500))git commit -m x"; do
  SECONDS=0; out="$(r7_hook "$shape")"
  [[ "$out" == *'"ask"'* && "$SECONDS" -lt 22 ]] && ok "R42 a slow pathspec list asks inside the hook timeout" || bad "R42 slow pathspec list: ${SECONDS}s ${out:0:60}"
done
rm "$R7/repo/new.js"
el="$(bash -c 'source "$1"; sleep() { command sleep 0.6; }; slow() { command sleep 20; }; SECONDS=0; dw_run_bounded 2 slow; echo "$? $SECONDS"' _ "$ROOT/bin/lib/bounded.sh" 2>/dev/null || true)"
[[ "${el%% *}" == 124 && "${el##* }" -le 4 ]] && ok "R43 the time limit holds when each poll is slow" || bad "R43 time limit by wall clock: rc/seconds=$el"
rm -rf "$R7"


# --- fix-scope.sh and check-workspace W8 ---
FS="$(mktemp -d)"; fsg() { git -C "$FS/r" -c user.email=a@b -c user.name=a "$@"; }
mkdir -p "$FS/r/tests"; git -C "$FS/r" init -q
printf 'a\n' >"$FS/r/a.js"; printf 'o\n' >"$FS/r/other.js"; fsg add -A; fsg commit -qm base; fs_base="$(fsg rev-parse HEAD)"
printf 'a\nb\nc\nd\ne\n' >"$FS/r/a.js"; fsg commit -qam ticket
fs_run() { (cd "$FS/r" && "$ROOT/bin/fix-scope.sh" --base "$fs_base" "$@" >/dev/null 2>&1); echo $?; }
printf 'a\nB\nc\nd\ne\n' >"$FS/r/a.js"; printf '1\n2\n3\n4\n5\n' >"$FS/r/tests/a.test.js"
[[ "$(fs_run)" == 0 ]] && ok "fix-scope passes a narrow fix with a new test" || bad "fix-scope passes a narrow fix with a new test"
printf 'x\n' >"$FS/r/other.js"
[[ "$(fs_run)" == 1 ]] && ok "fix-scope fails a file outside the ticket" || bad "fix-scope fails a file outside the ticket"
printf -- '| R-01 | P1 | other.js:1 |\n' >"$FS/review.md"
[[ "$(fs_run --review "$FS/review.md")" == 0 ]] && ok "fix-scope allows a finding location" || bad "fix-scope allows a finding location"
fsg checkout -q other.js; printf 'a\nB\nC\nD\nE\nf\ng\n' >"$FS/r/a.js"
[[ "$(fs_run)" == 1 ]] && ok "fix-scope fails a fix larger than the ticket" || bad "fix-scope fails a fix larger than the ticket"
fsg checkout -q a.js; mkdir -p "$FS/r/worklogs/T"; printf 'log\n' >"$FS/r/worklogs/T/06c-fix-log.md"
[[ "$(fs_run)" == 0 ]] && ok "fix-scope ignores an in-repo worklog" || bad "fix-scope ignores an in-repo worklog"
[[ "$(fs_run --base nope)" == 2 ]] && ok "fix-scope rejects an unknown base" || bad "fix-scope rejects an unknown base"
W8="$FS/ws/demo"; mkdir -p "$W8/domain-knowledge/coaching-tickets" "$W8/worklogs"
printf -- '- **Slug:** demo\n' >"$W8/PROJECT.md"; : >"$W8/domain-knowledge/INDEX.md"
w8() { DEV_WORKFLOW_WORKSPACES_ROOT="$FS/ws" DEV_WORKFLOW_PLUGIN="$ROOT" "$ROOT/bin/check-workspace.sh" demo 2>&1 || true; }
w8t="$W8/domain-knowledge/coaching-tickets/001-x.md"
printf -- '- **Status:** CLOSED\n- **Conflict check:** none found — searched:\n  business.md:1-80\n' >"$w8t"
grep -q '^PASS  W8' <<<"$(w8)" && ok "W8 accepts a searched-files list" || bad "W8 accepts a searched-files list"
printf -- '- **Status:** CLOSED\n- **Conflict check:** none found\n' >"$w8t"
grep -q '^WARN  W8' <<<"$(w8)" && ok "W8 warns on a bare none found" || bad "W8 warns on a bare none found"
rm -rf "$FS"

# Skill and agent descriptions are loaded into every session: keep them within a byte ceiling.
desc_bytes="$(for f in "$ROOT"/skills/*/SKILL.md "$ROOT"/agents/*.md; do awk '/^---$/{n++; next} n==1{ if (/^[a-zA-Z-]+:/) p=/^description:/; if(p) print }' "$f"; done | wc -c | tr -d ' ')"
[[ "$desc_bytes" -le 2600 ]] && ok "always-loaded descriptions stay within 2600 bytes" || bad "always-loaded descriptions are $desc_bytes bytes (ceiling 2600)"

# --- start + decompose merged: nothing lost, nothing dangling ---
stage_list() { bash -c 'eval "$(grep -m1 "^STAGES=" "$1")"; printf "%s\n" "${STAGES[@]}" | sort' _ "$1"; }
skill_dirs="$(for d in "$ROOT"/skills/*/SKILL.md; do basename "$(dirname "$d")"; done | sort)"
[[ "$(stage_list "$ROOT/install.sh")" == "$skill_dirs" && "$(stage_list "$ROOT/uninstall.sh")" == "$skill_dirs" ]] && ok "STAGES match the skill directories" || bad "STAGES match the skill directories"
epic_missing=""
for lit in 'ownership matrix' 'contract-freeze' 'dag-check' 'Status: DRAFT' 'estimate, confirmed at' 'does not substitute for any child' 'dual CONFIRM' 'No child worklog opens before' 'draft edge, stop'; do
  tr '\n' ' ' <"$ROOT/references/epic.md" | tr -s ' ' | grep -qF -- "$lit" || epic_missing+=" [$lit]"
done
[[ -z "$epic_missing" ]] && ok "epic.md keeps the split rules" || bad "epic.md lost:$epic_missing"
grep -q 'references/epic.md' "$ROOT/skills/start/SKILL.md" && grep -qi 'epic' <<<"$(sed -n 1,8p "$ROOT/skills/start/SKILL.md")" && ok "start routes epics" || bad "start routes epics"
dangling=""
for r in $(grep -ohE 'references/[a-z0-9-]+\.md' "$ROOT"/skills/*/SKILL.md "$ROOT"/references/*.md "$ROOT"/rules/*.md "$ROOT"/agents/*.md | sort -u); do [[ -f "$ROOT/$r" ]] || dangling+=" $r"; done
[[ -z "$dangling" ]] && ok "every referenced references/*.md exists" || bad "missing references:$dangling"

# --- hooks are scoped to the session that used dev-workflow ---
SS="$(mktemp -d)"; SS="$(cd "$SS" && pwd -P)"
mkdir -p "$SS/ws/demo/worklogs/AB-1" "$SS/repo" "$SS/t/skill/subagents" "$SS/t/sub/subagents"
ssg() { git -C "$SS/repo" -c user.email=a@b -c user.name=a "$@"; }
git -C "$SS/repo" init -q; : >"$SS/repo/mine.js"; : >"$SS/repo/other.js"; ssg add -A; ssg commit -qm i; ssg checkout -qb feat/AB-1
printf '## Repos\n| Repo slug | Path |\n|---|---|\n| repo | %s |\n' "$SS/repo" >"$SS/ws/demo/PROJECT.md"
printf -- '- **Risk:** ☑ P1\n' >"$SS/ws/demo/worklogs/AB-1/INDEX.md"
printf 'x\n' >"$SS/repo/mine.js"; printf 'x\n' >"$SS/repo/other.js"
slash='{"type":"user","message":{"role":"user","content":"<command-message>dev-workflow:build</command-message>"}}'
tool='{"type":"assistant","content":[{"type":"tool_use","name":"Skill","input":{"skill":"dev-workflow:plan"}}]}'
edit() { printf '{"type":"tool_use","name":"Edit","input":{"replace_all":false,"file_path":"%s","old_string":"a"}}\n' "$1"; }
printf '%s\n' '{"type":"user","message":{"content":"hi"}}' '{"content":"quoted \"content\":\"<command-message>dev-workflow:build"}' >"$SS/t/none.jsonl"
{ echo "$slash"; edit "$SS/repo/mine.js"; } >"$SS/t/edit.jsonl"
echo "$tool" >"$SS/t/read.jsonl"
{ echo "$slash"; edit "$SS/repo/clean.js"; } >"$SS/t/cleanfile.jsonl"
echo "$slash" >"$SS/t/sub.jsonl"; edit "$SS/repo/mine.js" >"$SS/t/sub/subagents/a.jsonl"
ss_stop() { printf '{"hook_event_name":"Stop","stop_hook_active":false,"cwd":"%s"%s}' "$SS/repo" "$1" |
  DEV_WORKFLOW_WORKSPACES_ROOT="$SS/ws" bash "$ROOT/bin/hook-stop.sh"; }
tp() { printf ',"transcript_path":"%s"' "$SS/t/$1.jsonl"; }
ss_expect() { local label="$1" want="$2" got="$3"; if [[ "$got" == *"$want"* ]]; then ok "$label"; else bad "$label: $got"; fi; }
ss_expect "session: stop without transcript keeps blocking" '"block"' "$(ss_stop '')"
ss_expect "session: stop quiet without a skill" '{}' "$(ss_stop "$(tp none)")"
ss_expect "session: stop blocks its own dirty edit" '"block"' "$(ss_stop "$(tp edit)")"
ss_expect "session: stop quiet for a skill with no code edit" '{}' "$(ss_stop "$(tp read)")"
ss_expect "session: stop quiet when only others' files are dirty" '{}' "$(ss_stop "$(tp cleanfile)")"
ss_expect "session: stop sees subagent edits" '"block"' "$(ss_stop "$(tp sub)")"
ss_guard() { printf '{"hook_event_name":"PreToolUse","tool_input":{"command":"git add -A && git commit -m x"},"cwd":"%s"%s}' "$SS/repo" "$1" |
  DEV_WORKFLOW_WORKSPACES_ROOT="$SS/ws" bash "$ROOT/bin/hook-guard.sh"; }
ss_expect "session: guard quiet without a skill" '{}' "$(ss_guard "$(tp none)")"
ss_expect "session: guard asks with a skill" '"ask"' "$(ss_guard "$(tp read)")"
ss_expect "session: guard asks without a transcript" '"ask"' "$(ss_guard '')"
ss_expect "session: start silent for a new session" '{}' "$(printf '{"hook_event_name":"SessionStart","cwd":"%s"%s}' "$SS/repo" "$(tp missing)" | DEV_WORKFLOW_HARNESS_ALWAYS=1 bash "$ROOT/bin/hook-session.sh")"
for s in status check feedback clean learning coaching; do
  printf '{"type":"assistant","content":[{"type":"tool_use","name":"Skill","input":{"skill":"dev-workflow:%s"}}]}\n{"type":"user","message":{"content":"<command-message>dev-workflow:%s</command-message>"}}\n' "$s" "$s" >"$SS/t/ro.jsonl"
  ss_expect "session: $s does not arm the commit guard" '{}' "$(ss_guard "$(tp ro)")"
done
printf '{"message":{"content":"<command-message>dev-workflow</command-message>"}}\n' >"$SS/t/bare.jsonl"
ss_expect "session: bare /dev-workflow arms the guard" '"ask"' "$(ss_guard "$(tp bare)")"
cat "$SS/t/ro.jsonl" "$SS/t/bare.jsonl" >"$SS/t/both.jsonl"
ss_expect "session: a later delivery skill arms the guard" '"ask"' "$(ss_guard "$(tp both)")"
rm -rf "$SS"

printf 'RESULT: %s passed, %s failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
