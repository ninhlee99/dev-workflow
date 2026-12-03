#!/usr/bin/env bash
# fix-scope.sh — is the uncommitted :fix delta still a narrow fix?
# Usage: fix-scope.sh --base <ref> [--review <06-review-qa.md>]   (run in the product repo)
# Ticket = <base>...HEAD (committed). Fix = HEAD -> working tree, untracked included.
# Exit: 0 narrow · 1 stop and route to :plan/:clarify · 2 usage/cannot measure.
set -euo pipefail

base=""; review=""
die() { echo "fix-scope: $1" >&2; exit 2; }
while [[ $# -gt 0 ]]; do
  case "$1" in
    --base) base="${2:-}"; shift 2 || die "--base needs a value" ;;
    --review) review="${2:-}"; shift 2 || die "--review needs a value" ;;
    *) die "unknown argument $1" ;;
  esac
done
[[ -n "$base" ]] || die "--base <ref> is required"
top="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not a git repository"
cd "$top"
git rev-parse --verify -q "$base^{commit}" >/dev/null || die "unknown base $base"
[[ -z "$review" || -f "$review" ]] || die "review file not found: $review"

is_test() { grep -qE '(^|/)(tests?|spec|__tests__)/|[._-](test|spec)\.[A-Za-z0-9]+$|(^|/)test_[^/]*$' <<<"$1"; }
git_n() { git -c core.quotePath=false "$@"; }

ticket="$(git_n diff --numstat --no-renames "$base...HEAD")" || die "cannot diff against $base"
fix="$(git_n diff --numstat --no-renames HEAD)" || die "cannot diff the working tree"
while IFS= read -r f; do
  [[ -n "$f" ]] || continue
  # Worklog artifacts can live inside the product repo (same filter as hook-stop.sh).
  grep -qE '(^|/)(worklogs|\.workspaces|\.experience)/' <<<"$f" && continue
  n="$(awk 'END{print NR}' "$f" 2>/dev/null || echo 0)"
  fix+=$'\n'"$n"$'\t0\t'"$f"
done < <(git_n ls-files --others --exclude-standard)

allowed="$(cut -f3 <<<"$ticket")"
if [[ -n "$review" ]]; then
  # path:line tokens anywhere in the review = finding locations
  allowed+=$'\n'"$(grep -oE '[A-Za-z0-9_./-]+\.[A-Za-z0-9]+:[0-9]+' "$review" | sed 's/:[0-9]*$//' || true)"
fi

ticket_lines=0
while IFS=$'\t' read -r a d f; do
  [[ -n "$f" ]] || continue
  is_test "$f" && continue
  [[ "$a" == "-" ]] && a=0; [[ "$d" == "-" ]] && d=0
  ticket_lines=$((ticket_lines + a + d))
done <<<"$ticket"

fix_lines=0; outside=""
while IFS=$'\t' read -r a d f; do
  [[ -n "$f" ]] || continue
  is_test "$f" && continue
  grep -qE '(^|/)(worklogs|\.workspaces|\.experience)/' <<<"$f" && continue
  [[ "$a" == "-" ]] && a=0; [[ "$d" == "-" ]] && d=0
  fix_lines=$((fix_lines + a + d))
  grep -qxF -- "$f" <<<"$allowed" || outside+=" $f"
done <<<"$fix"

echo "ticket_lines=$ticket_lines fix_lines=$fix_lines (test files excluded)"
rc=0
if [[ -n "$outside" ]]; then echo "FAIL: fix touches files outside the ticket diff and finding locations:$outside"; rc=1; fi
if [[ "$ticket_lines" -eq 0 ]]; then
  echo "NOTE: no committed ticket lines against $base; size rule not evaluated"
elif [[ "$fix_lines" -gt "$ticket_lines" ]]; then
  echo "FAIL: fix more than doubles the changed lines"; rc=1
fi
[[ "$rc" -eq 0 ]] && echo "RESULT: PASS" || echo "RESULT: FAIL — stop; route to :plan/:clarify"
exit "$rc"
