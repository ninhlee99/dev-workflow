#!/usr/bin/env bash
# diff-hygiene.sh — Deterministic diff hygiene & secret/debugger/focused-test scanner,
# plus test-integrity checks: newly skipped tests (FAIL), type/lint suppressions and
# assertions deleted from test files (WARN; FAIL with --strict).
# Usage:
#   diff-hygiene.sh [--repo <path>] [--staged] [--range <base..head>] [--allow-console] [--strict]
# Exit 0 = clean, Exit 1 = hygiene defect found, Exit 2 = usage/git error.
set -euo pipefail

REPO="."
STAGED=0
RANGE=""
ALLOW_CONSOLE=0
STRICT=0

usage() {
  echo "Usage: $(basename "$0") [--repo <path>] [--staged] [--range <base..head>] [--allow-console] [--strict]" >&2
  exit 2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) [[ $# -ge 2 ]] || usage; REPO="$2"; shift 2 ;;
    --staged) STAGED=1; shift ;;
    --range) [[ $# -ge 2 ]] || usage; RANGE="$2"; shift 2 ;;
    --allow-console) ALLOW_CONSOLE=1; shift ;;
    --strict) STRICT=1; shift ;;
    -h|--help) usage ;;
    *) echo "Unknown arg: $1" >&2; usage ;;
  esac
done

git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  echo "ERROR: not a git repository: $REPO" >&2
  exit 2
}

diff_txt=""
if [[ -n "$RANGE" ]]; then
  diff_txt="$(git -C "$REPO" diff -U0 "$RANGE" 2>/dev/null || true)"
elif [[ "$STAGED" -eq 1 ]]; then
  diff_txt="$(git -C "$REPO" diff --cached -U0 2>/dev/null || true)"
else
  diff_txt="$(git -C "$REPO" diff HEAD -U0 2>/dev/null || true)"
fi

fails=0
warns=0

_scan_diff() {
  local txt="$1"
  [[ -n "$txt" ]] || return 0
  local hits
  hits="$(printf '%s\n' "$txt" | awk -v allow_con="$ALLOW_CONSOLE" -v strict="$STRICT" '
    # The plugin checker sources and suites quote the patterns they hunt for.
    function self_file(f) { return f ~ /(^|\/)(bin\/(check-gates|hook-guard|diff-hygiene)\.sh|tests\/(regression|install|uninstall|update)\.sh)$/ }
    function is_assert(l) { return l ~ /(expect\(|assert|should[. ]|\.to(Be|Equal|Have|Match|Throw)|must_|refute)/ }
    function is_test(f) { return f ~ /(^|\/)(tests?|spec|__tests__)\/|[._-](test|spec)\.[A-Za-z]+$|_test\.(go|py|rb)$|(^|\/)test_[^\/]*\.py$/ }
    /^--- a\// { old = substr($0, 7); next }
    /^\+\+\+ b\// { cur = substr($0, 7); next }
    /^-[^-]/ {
      if (self_file(old)) next
      if (is_test(old) && is_assert(substr($0, 2))) {
        if (!(old in rem)) rem_line[old] = substr($0, 2)
        rem[old]++
      }
      next
    }
    END {
      for (f in rem) if (rem[f] > add[f] + 0)
        print (strict ? "FAIL" : "WARN") "\tremoved-assertion\t" f "\t" (rem[f] - add[f]) " net assertion line(s) removed, e.g. " rem_line[f]
    }
    /^\+[^+]/ {
      line = substr($0, 2)
      if (is_test(cur) && is_assert(line)) add[cur]++
      # Skip plugin checker/scanner definitions themselves
      if (self_file(cur)) next
      if (line ~ /(AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|-----BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----|gh[po]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|glpat-[A-Za-z0-9_-]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|(sk|rk)_live_[0-9a-zA-Z]{24,})/) {
        print "FAIL\tsecret\t" cur "\t" line
      }
      if (line ~ /((test|it|describe|context|suite)\.only\(|fit\(|fdescribe\()/) {
        print "FAIL\tfocused-test\t" cur "\t" line
      }
      doc = (cur ~ /\.(md|mdx|markdown|txt|rst|adoc)$/)
      if (!doc && (line ~ /((test|it|describe|context|suite)\.(skip|todo)\(|(^|[^[:alnum:]_])x(it|describe|test)\(|@pytest\.mark\.skip|@(Disabled|Ignore)([^[:alnum:]]|$)|t\.Skip\()/ ||
          (is_test(cur) && line ~ /^[[:space:]]*(skip|pending)([[:space:]]*\(|[[:space:]]+["'\'']|[[:space:]]*$)/))) {
        print "FAIL\tskipped-test\t" cur "\t" line
      }
      if (!doc && line ~ /(@ts-ignore|@ts-nocheck|@ts-expect-error|eslint-disable|rubocop:disable|# *noqa|# *type: *ignore|nolint|[^[:alnum:]_]as any([^[:alnum:]_]|$)|@SuppressWarnings|# *pylint: *disable)/) {
        print (strict ? "FAIL" : "WARN") "\tsuppression\t" cur "\t" line
      }
      if (line ~ /(binding\.pry|pdb\.set_trace|byebug|debugger;)/) {
        print "FAIL\tdebugger\t" cur "\t" line
      }
      if (allow_con == 0 && cur ~ /\.(ts|tsx|js|jsx|mjs|cjs)$/ && line ~ /console\.log\(/) {
        print "WARN\tconsole.log\t" cur "\t" line
      }
      if (line ~ /(^|[^[:alnum:]])(TODO|FIXME|XXX)([^[:alnum:]]|$)/) {
        print "WARN\ttodo\t" cur "\t" line
      }
    }
  ')"
  while IFS=$'\t' read -r lvl kind file snippet; do
    [[ -z "$lvl" ]] && continue
    if [[ "$lvl" == "FAIL" ]]; then
      echo "FAIL [$kind] $file: $snippet" >&2
      fails=$((fails + 1))
    else
      echo "WARN [$kind] $file: $snippet" >&2
      warns=$((warns + 1))
    fi
  done <<< "$hits"
}

_scan_diff "$diff_txt"

if [[ "$fails" -gt 0 ]]; then
  echo "RESULT: FAIL ($fails hygiene defect(s), $warns warning(s))"
  exit 1
fi
echo "RESULT: PASS (0 hygiene defects, $warns warning(s))"
exit 0
