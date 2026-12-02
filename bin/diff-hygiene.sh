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

# The checker-source exemption below applies only when scanning this plugin itself:
# in any other repo, a file named tests/install.sh must still be secret-scanned.
PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=lib/secrets.sh
source "$PLUGIN_DIR/bin/lib/secrets.sh"
REPO_TOP="$(cd "$(git -C "$REPO" rev-parse --show-toplevel)" && pwd -P)"
SELF_REPO=0
[[ "$REPO_TOP" == "$PLUGIN_DIR" ]] && SELF_REPO=1

diff_txt=""
if [[ -n "$RANGE" ]]; then
  diff_txt="$(git -C "$REPO" -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ -U0 "$RANGE" --)" || { echo "ERROR: cannot diff range: $RANGE" >&2; exit 2; }
elif [[ "$STAGED" -eq 1 ]]; then
  diff_txt="$(git -C "$REPO" -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ --cached -U0)" || { echo "ERROR: git diff --cached failed" >&2; exit 2; }
else
  # Before the first commit there is no HEAD: the staged diff is the whole change.
  if git -C "$REPO" rev-parse -q --verify HEAD >/dev/null; then base=HEAD; else base=--cached; fi
  diff_txt="$(git -C "$REPO" -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ "$base" -U0)" || { echo "ERROR: git diff failed" >&2; exit 2; }
  # `git diff HEAD` omits untracked files: a brand-new file holding a secret or
  # a focused test would otherwise pass. Append them as /dev/null diffs.
  while IFS= read -r -d "" untracked; do
    # Same carve-out as hook-stop.sh: workflow notes may quote the patterns.
    [[ "$untracked" =~ (^|/)(worklogs|\.workspaces|\.experience)/ ]] && continue
    diff_txt="$diff_txt
$(git -C "$REPO" -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ --no-index -U0 -- /dev/null "$untracked" 2>/dev/null | LC_ALL=C awk -v p="$untracked" '/^\+\+\+ b\//{print "+++ b/" p; next} {print}' || true)"
  done < <(cd "$REPO" && git ls-files -z --others --exclude-standard 2>/dev/null)
fi

fails=0
warns=0

_scan_diff() {
  local txt="$1"
  [[ -n "$txt" ]] || return 0
  local hits
  # grep, not awk, matches secrets: older mawk (Ubuntu 22.04) has no {n} intervals.
  local secret_lines
  secret_lines="$({ LC_ALL=C grep -anE "$DW_SECRET_ERE" <<<"$txt" || true; } | LC_ALL=C cut -d: -f1 | tr '\n' ' ')"
  hits="$(printf '%s\n' "$txt" | LC_ALL=C awk -v allow_con="$ALLOW_CONSOLE" -v strict="$STRICT" -v self_repo="$SELF_REPO" -v secret_lines="$secret_lines" '
    BEGIN { n = split(secret_lines, a, " "); for (i = 1; i <= n; i++) secret[a[i]] = 1 }
    # The plugin checker sources and suites quote the patterns they hunt for.
    function self_file(f) { return self_repo == 1 && f ~ /(^|\/)(bin\/(check-gates|hook-guard|diff-hygiene)\.sh|bin\/lib\/secrets\.sh|tests\/[^\/]+\.sh|fixtures\/.*)$/ }
    function is_assert(l) { return l ~ /(expect\(|assert|should[. ]|\.to(Be|Equal|Have|Match|Throw)|must_|refute)/ }
    function is_test(f) { return f ~ /(^|\/)(tests?|spec|__tests__)\/|[._-](test|spec)\.[A-Za-z]+$|_test\.(go|py|rb)$|(^|\/)test_[^\/]*\.py$/ }
    /^--- (a\/|\/dev\/null)/ { old = ($0 == "--- /dev/null" ? "" : substr($0, 7)); next }
    /^\+\+\+ b\// { cur = substr($0, 7); next }
    /^-/ {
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
    /^\+/ {
      line = substr($0, 2)
      if (is_test(cur) && is_assert(line)) add[cur]++
      # Skip plugin checker/scanner definitions themselves
      if (self_file(cur)) next
      if (NR in secret) {
        print "FAIL\tsecret\t" cur "\t" line
      }
      if (line ~ /((test|it|describe|context|suite)\.only\(|(^|[^[:alnum:]_.])(fit|fdescribe)\()/) {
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
