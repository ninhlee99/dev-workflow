#!/usr/bin/env bash
# evolve-eval.sh — Harness² deterministic eval gate before composing harness edits.
# Runs syntax, context budget, fixtures, test suites, and Antigravity validation.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SKIP_SUITES=0
BUDGET_ONLY=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-suites) SKIP_SUITES=1; shift ;;
    --budget-only) BUDGET_ONLY=1; shift ;;
    -h|--help)
      echo "Usage: $(basename "$0") [--skip-suites] [--budget-only]"
      exit 0
      ;;
    *) echo "Unknown flag: $1" >&2; exit 2 ;;
  esac
done

echo "==> 1. Shell syntax check"
# `bash -n a b c` parses only `a` (the rest become positional args): check each file.
syntax_fails=0
for sh_file in "$PLUGIN_DIR"/install.sh "$PLUGIN_DIR"/update.sh "$PLUGIN_DIR"/uninstall.sh \
  "$PLUGIN_DIR"/hosts/antigravity/rebuild.sh \
  "$PLUGIN_DIR"/bin/*.sh "$PLUGIN_DIR"/bin/lib/*.sh "$PLUGIN_DIR"/tests/*.sh; do
  [[ -f "$sh_file" ]] || continue
  bash -n "$sh_file" || { echo "FAIL: syntax error in ${sh_file#"$PLUGIN_DIR"/}" >&2; syntax_fails=$((syntax_fails + 1)); }
done
[[ "$syntax_fails" -eq 0 ]] || exit 1
echo "PASS: shell syntax"

echo "==> 2. Zero Python check"
if grep -rnE '(^|[:|;&`([:space:]])python[23]?([[:space:]]|$)' "$PLUGIN_DIR/bin" "$PLUGIN_DIR/tests" 2>/dev/null | grep -vE ':[^:]+:[[:space:]]*(#|ok |bad )|grep '; then
  echo "FAIL: Python invocation found in bin/ or tests/" >&2
  exit 1
fi
echo "PASS: zero Python in bin/ and tests/"

echo "==> 3. Context budget check (Harness² bloat guard)"
"$PLUGIN_DIR/bin/experience-log.sh" budget --strict
if [[ "$BUDGET_ONLY" -eq 1 ]]; then
  echo "RESULT: PASS (budget-only)"
  exit 0
fi

echo "==> 4. Fixture & pilot baseline"
DEV_WORKFLOW_WORKSPACES_ROOT="$PLUGIN_DIR/fixtures" "$PLUGIN_DIR/bin/check-workspace.sh" demo >/dev/null
DEV_WORKFLOW_WORKSPACES_ROOT="$PLUGIN_DIR/fixtures" "$PLUGIN_DIR/bin/check-gates.sh" PASS-G9 --project demo --min G9 --strict >/dev/null
"$PLUGIN_DIR/bin/pilot-score.sh" "$PLUGIN_DIR/fixtures/workspaces/demo/pilot/PILOT-v0.4.md" >/dev/null
echo "PASS: workspace, strict G9, pilot-score"

echo "==> 4b. Host manifest & bundle parity"
base_ver="$(sed -nE 's/.*"version"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$PLUGIN_DIR/plugin.json" | head -1)"
[[ -n "$base_ver" ]] || { echo "FAIL: missing version in plugin.json" >&2; exit 1; }
for mf in "$PLUGIN_DIR"/.claude-plugin/plugin.json "$PLUGIN_DIR"/.claude-plugin/marketplace.json \
  "$PLUGIN_DIR"/.codex-plugin/plugin.json "$PLUGIN_DIR"/.cursor-plugin/plugin.json \
  "$PLUGIN_DIR"/.cursor-plugin/marketplace.json "$PLUGIN_DIR"/hosts/antigravity/plugin.json; do
  [[ -f "$mf" ]] || continue
  while IFS= read -r v; do
    [[ "$v" == "$base_ver" ]] || { echo "FAIL: version $v != $base_ver in ${mf#"$PLUGIN_DIR"/}" >&2; exit 1; }
  done < <(sed -nE 's/.*"version"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$mf")
done
for hf in "$PLUGIN_DIR/hooks.json" "$PLUGIN_DIR/.claude-plugin/hooks.json" "$PLUGIN_DIR/hosts/antigravity/hooks.json"; do
  [[ -f "$hf" ]] || continue
  hf_base="$PLUGIN_DIR"
  [[ "$hf" == "$PLUGIN_DIR/hosts/antigravity/"* ]] && hf_base="$PLUGIN_DIR/hosts/antigravity"
  while IFS= read -r cmd; do
    rel="${cmd#\$\{CLAUDE_PLUGIN_ROOT\}/}"
    rel="${rel#./}"
    [[ -x "$hf_base/$rel" ]] || { echo "FAIL: hook target not executable ($cmd) in ${hf#"$PLUGIN_DIR"/}" >&2; exit 1; }
  done < <(sed -nE 's/.*"command"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$hf")
done
# The bundle is a gitignored build artifact: a fresh clone (CI) has none to compare.
bundle_built=0
[[ -d "$PLUGIN_DIR/hosts/antigravity/bin" ]] && bundle_built=1
if [[ "$bundle_built" -eq 1 ]]; then
  for a in "$PLUGIN_DIR"/agents/*.md; do
    if ! bash "$PLUGIN_DIR/hosts/antigravity/agy-agent.sh" "$a" | cmp -s - "$PLUGIN_DIR/hosts/antigravity/agents/$(basename "$a")"; then
      echo "FAIL: hosts/antigravity/agents out of sync (run bash hosts/antigravity/rebuild.sh)" >&2
      exit 1
    fi
  done
  for sub in bin rules references templates skills assets hooks.json; do
    if ! diff -rq -x _vendor "$PLUGIN_DIR/$sub" "$PLUGIN_DIR/hosts/antigravity/$sub" >/dev/null 2>&1; then
      echo "FAIL: hosts/antigravity/$sub out of sync (run bash hosts/antigravity/rebuild.sh)" >&2
      exit 1
    fi
  done
  echo "PASS: manifest & bundle parity (v$base_ver)"
else
  echo "PASS: manifest parity (v$base_ver); antigravity bundle not built, parity skipped"
fi

if [[ "$SKIP_SUITES" -eq 0 && "${DEV_WORKFLOW_IN_EVAL:-0}" -eq 0 ]]; then
  export DEV_WORKFLOW_IN_EVAL=1
  echo "==> 5. Full test suites"
  bash "$PLUGIN_DIR/tests/regression.sh"
  bash "$PLUGIN_DIR/tests/install.sh"
  bash "$PLUGIN_DIR/tests/uninstall.sh"
  bash "$PLUGIN_DIR/tests/update.sh"
fi

if [[ "$bundle_built" -eq 1 ]] && command -v agy >/dev/null 2>&1; then
  echo "==> 6. Antigravity strict validate"
  agy plugin validate "$PLUGIN_DIR/hosts/antigravity" --strict
fi

echo "RESULT: PASS (Harness² eval gate)"
