#!/usr/bin/env bash
# experience-log.sh — Harness² Experience Store & context-budget guard (pure Bash/awk).
# Usage:
#   experience-log.sh record --kind <kind> [--project <slug>] [--ticket <id>] [--pattern <tag>] [--gap <text>] [--evidence <path>]
#   experience-log.sh summary [--min-count N] [--min-tickets N] [--ticket <id>] [--json]
#     --min-count   total events per pattern
#     --min-tickets distinct tickets OR distinct projects per pattern (recurrence rule)
#     --ticket      only events of one ticket (per-ticket loop cost for :status)
#   experience-log.sh budget [--strict]   (--strict: references over DEV_WORKFLOW_MAX_REF_LINES also FAIL)
#   experience-log.sh anti-regression [--window N] [--json]   (compare N tickets before/after evolve_applied)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"
# shellcheck source=lib/json.sh
source "$SCRIPT_DIR/lib/json.sh"

_resolve_experience_file() {
  if [[ -n "${DEV_WORKFLOW_EXPERIENCE_DIR:-}" ]]; then
    printf '%s/events.jsonl\n' "$DEV_WORKFLOW_EXPERIENCE_DIR"
    return
  fi
  if [[ -n "${DEV_WORKFLOW_WORKSPACES_ROOT:-}" ]]; then
    printf '%s/.experience/events.jsonl\n' "$DEV_WORKFLOW_WORKSPACES_ROOT"
    return
  fi
  if [[ -n "${DEV_WORKFLOW_WORKSPACES_ROOT_RESOLVED:-}" ]]; then
    printf '%s/.experience/events.jsonl\n' "$DEV_WORKFLOW_WORKSPACES_ROOT_RESOLVED"
    return
  fi
  local r
  while IFS= read -r r; do
    [[ -n "$r" && -d "$r/.experience" ]] && { printf '%s/.experience/events.jsonl\n' "$r"; return; }
  done < <(_dw_collect_workspace_roots 2>/dev/null || true)
  printf '%s/.experience/events.jsonl\n' "$HOME/.workspaces"
}

cmd_record() {
  local kind="" project="" ticket="" pattern="" gap="" evidence=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --kind) [[ $# -ge 2 ]] || { echo "ERROR: --kind requires a value" >&2; exit 2; }; kind="$2"; shift 2 ;;
      --project) [[ $# -ge 2 ]] || { echo "ERROR: --project requires a value" >&2; exit 2; }; project="$2"; shift 2 ;;
      --ticket) [[ $# -ge 2 ]] || { echo "ERROR: --ticket requires a value" >&2; exit 2; }; ticket="$2"; shift 2 ;;
      --pattern) [[ $# -ge 2 ]] || { echo "ERROR: --pattern requires a value" >&2; exit 2; }; pattern="$2"; shift 2 ;;
      --gap) [[ $# -ge 2 ]] || { echo "ERROR: --gap requires a value" >&2; exit 2; }; gap="$2"; shift 2 ;;
      --evidence) [[ $# -ge 2 ]] || { echo "ERROR: --evidence requires a value" >&2; exit 2; }; evidence="$2"; shift 2 ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done
  [[ -n "$kind" ]] || { echo "ERROR: --kind required" >&2; exit 2; }
  [[ -n "$pattern" ]] || pattern="$kind"

  local f dir ts
  f="$(_resolve_experience_file)"
  dir="$(dirname "$f")"
  mkdir -p "$dir"
  ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '{"ts":%s,"kind":%s,"project":%s,"ticket":%s,"pattern":%s,"gap":%s,"evidence":%s}\n' \
    "$(_dw_json_escape "$ts")" \
    "$(_dw_json_escape "$kind")" \
    "$(_dw_json_escape "$project")" \
    "$(_dw_json_escape "$ticket")" \
    "$(_dw_json_escape "$pattern")" \
    "$(_dw_json_escape "$gap")" \
    "$(_dw_json_escape "$evidence")" >>"$f"
}

cmd_summary() {
  local min_count=1 min_tickets=0 only_ticket="" json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --min-count) [[ $# -ge 2 ]] || { echo "ERROR: --min-count requires a value" >&2; exit 2; }; min_count="$2"; shift 2 ;;
      --min-tickets) [[ $# -ge 2 ]] || { echo "ERROR: --min-tickets requires a value" >&2; exit 2; }; min_tickets="$2"; shift 2 ;;
      --ticket) [[ $# -ge 2 ]] || { echo "ERROR: --ticket requires a value" >&2; exit 2; }; only_ticket="$2"; shift 2 ;;
      --json) json=1; shift ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done
  local f
  f="$(_resolve_experience_file)"
  if [[ ! -f "$f" || ! -s "$f" ]]; then
    if [[ "$json" -eq 1 ]]; then
      printf '{"total_events":0,"patterns":[]}\n'
    else
      echo "experience-log: no events recorded yet ($f)"
    fi
    return 0
  fi

  local rows total
  total="$(wc -l < "$f" | tr -d ' ')"
  if [[ -n "$only_ticket" ]]; then
    total="$(grep -cF "\"ticket\":$(_dw_json_escape "$only_ticket")" "$f" || true)"
  fi
  rows="$(awk -v min_c="$min_count" -v min_t="$min_tickets" -v want_tk="$only_ticket" '
    function getf(line, key,    pat, s, val, idx, c, nxt) {
      pat = "\"" key "\":\""
      idx = index(line, pat)
      if (!idx) return ""
      s = substr(line, idx + length(pat))
      val = ""
      while (length(s) > 0) {
        c = substr(s, 1, 1)
        if (c == "\\") {
          nxt = substr(s, 2, 1)
          if (nxt == "n") val = val " "
          else if (nxt == "r") val = val ""
          else if (nxt == "t") val = val " "
          else if (nxt == "\"" || nxt == "\\" || nxt == "/") val = val nxt
          else val = val nxt
          s = substr(s, 3)
        } else if (c == "\"") {
          break
        } else {
          val = val c
          s = substr(s, 2)
        }
      }
      return val
    }
    {
      k = getf($0, "kind")
      p = getf($0, "pattern")
      pr = getf($0, "project")
      tk = getf($0, "ticket")
      gp = getf($0, "gap")
      ev = getf($0, "evidence")
      if (k == "" || p == "") next
      if (want_tk != "" && tk != want_tk) next
      key = k "\034" p
      cnt[key]++
      if (pr != "" && !seen_pr[key SUBSEP pr]++) pr_cnt[key]++
      if (tk != "" && !seen_tk[key SUBSEP tk]++) tk_cnt[key]++
      last_gap[key] = gp
      last_ev[key] = ev
    }
    END {
      for (key in cnt) {
        if (cnt[key] + 0 >= min_c + 0 && \
            (min_t + 0 == 0 || tk_cnt[key] + 0 >= min_t + 0 || pr_cnt[key] + 0 >= min_t + 0)) {
          printf "%d\034%d\034%d\034%s\034%s\034%s\n", cnt[key], pr_cnt[key]+0, tk_cnt[key]+0, key, last_gap[key], last_ev[key]
        }
      }
    }
  ' "$f" | sort -t$'\034' -k1,1nr)"

  if [[ "$json" -eq 1 ]]; then
    printf '{"total_events":%d,"patterns":[' "${total:-0}"
    local first=1 c pc tc k p g e
    while IFS=$'\034' read -r c pc tc k p g e; do
      [[ -z "$c" ]] && continue
      [[ $first -eq 1 ]] && first=0 || printf ','
      printf '{"count":%d,"projects":%d,"tickets":%d,"kind":%s,"pattern":%s,"last_gap":%s,"last_evidence":%s}' \
        "$c" "$pc" "$tc" \
        "$(_dw_json_escape "$k")" \
        "$(_dw_json_escape "$p")" \
        "$(_dw_json_escape "$g")" \
        "$(_dw_json_escape "$e")"
    done <<<"$rows"
    printf ']}\n'
    return 0
  fi

  echo "experience-log: $total event(s) in $f (min-count=$min_count, min-tickets=$min_tickets)"
  if [[ -z "$rows" ]]; then
    echo "  (no pattern meets min-count=$min_count, min-tickets=$min_tickets)"
    return 0
  fi
  printf '%-6s %-9s %-9s %-16s %-28s %s\n' "COUNT" "PROJECTS" "TICKETS" "KIND" "PATTERN" "LAST_GAP"
  while IFS=$'\034' read -r c pc tc k p g e; do
    [[ -z "$c" ]] && continue
    printf '%-6s %-9s %-9s %-16s %-28s %s\n' "$c" "$pc" "$tc" "$k" "$p" "$g"
  done <<<"$rows"
}

cmd_budget() {
  local strict=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --strict) strict=1; shift ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done

  local max_rules="${DEV_WORKFLOW_MAX_RULES_LINES:-30}"
  local max_agent="${DEV_WORKFLOW_MAX_AGENT_LINES:-40}"
  local max_start="${DEV_WORKFLOW_MAX_START_LINES:-250}"
  local max_skill="${DEV_WORKFLOW_MAX_SKILL_LINES:-180}"
  local root="${DEV_WORKFLOW_PLUGIN_TARGET:-$PLUGIN_DIR}"
  local fails=0

  if [[ -f "$root/rules/AGENTS.md" ]]; then
    local rlines
    rlines="$(wc -l < "$root/rules/AGENTS.md" | tr -d ' ')"
    if [[ "$rlines" -gt "$max_rules" ]]; then
      echo "FAIL budget: rules/AGENTS.md has $rlines lines (> $max_rules)"
      fails=$((fails + 1))
    else
      echo "PASS budget: rules/AGENTS.md ($rlines/$max_rules lines)"
    fi
  fi

  local sf name lim lines
  shopt -s nullglob
  for sf in "$root"/agents/*.md; do
    lines="$(wc -l < "$sf" | tr -d ' ')"
    if [[ "$lines" -gt "$max_agent" ]]; then
      echo "FAIL budget: agents/$(basename "$sf") has $lines lines (> $max_agent)"
      fails=$((fails + 1))
    fi
  done
  for sf in "$root"/skills/*/SKILL.md; do
    name="$(basename "$(dirname "$sf")")"
    lim="$max_skill"
    [[ "$name" == "start" ]] && lim="$max_start"
    lines="$(wc -l < "$sf" | tr -d ' ')"
    if [[ "$lines" -gt "$lim" ]]; then
      echo "FAIL budget: skills/$name/SKILL.md has $lines lines (> $lim)"
      fails=$((fails + 1))
    fi
  done
  local max_ref="${DEV_WORKFLOW_MAX_REF_LINES:-250}"
  for sf in "$root"/references/*.md; do
    lines="$(wc -l < "$sf" | tr -d ' ')"
    if [[ "$lines" -gt "$max_ref" ]]; then
      if [[ "$strict" -eq 1 ]]; then
        echo "FAIL budget: references/$(basename "$sf") has $lines lines (> $max_ref)"
        fails=$((fails + 1))
      else
        echo "WARN budget: references/$(basename "$sf") has $lines lines (> $max_ref) — consider splitting"
      fi
    fi
  done
  shopt -u nullglob

  if [[ "$fails" -gt 0 ]]; then
    echo "RESULT: FAIL ($fails context-budget violation(s))"
    exit 1
  fi
  echo "RESULT: PASS (all rules/skills within context budget; strict=$strict)"
}

cmd_anti_regression() {
  local window=5 json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --window) [[ $# -ge 2 ]] || { echo "ERROR: --window requires a value" >&2; exit 2; }; window="$2"; shift 2 ;;
      --json) json=1; shift ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done
  [[ "$window" =~ ^[0-9]+$ && "$window" -gt 0 ]] || { echo "ERROR: --window must be positive integer" >&2; exit 2; }
  local f
  f="$(_resolve_experience_file)"
  if [[ ! -f "$f" || ! -s "$f" ]]; then
    if [[ "$json" -eq 1 ]]; then
      printf '{"window":%d,"evolutions":[]}\n' "$window"
    else
      echo "experience-log: no events recorded yet ($f)"
    fi
    return 0
  fi

  local rows
  rows="$(awk -v win="$window" '
    function getf(line, key,    pat, s, val, idx, c, nxt) {
      pat = "\"" key "\":\""
      idx = index(line, pat)
      if (!idx) return ""
      s = substr(line, idx + length(pat))
      val = ""
      while (length(s) > 0) {
        c = substr(s, 1, 1)
        if (c == "\\") {
          nxt = substr(s, 2, 1)
          if (nxt == "n" || nxt == "t") val = val " "
          else if (nxt != "r") val = val nxt
          s = substr(s, 3)
        } else if (c == "\"") {
          break
        } else {
          val = val c
          s = substr(s, 2)
        }
      }
      return val
    }
    {
      n++
      ts[n] = getf($0, "ts")
      kd[n] = getf($0, "kind")
      tk[n] = getf($0, "ticket")
      gp[n] = getf($0, "gap")
      if (kd[n] == "evolve_applied") {
        ec++
        ev_idx[ec] = n
      }
    }
    END {
      for (e = 1; e <= ec; e++) {
        pos = ev_idx[e]
        bt = 0; bf = 0
        split("", b_seen)
        for (i = pos - 1; i >= 1; i--) {
          if (tk[i] == "") continue
          if (!b_seen[tk[i]]) {
            if (bt >= win) continue
            b_seen[tk[i]] = 1
            bt++
          }
          if (kd[i] == "fix_loop" || kd[i] == "gate_fail" || kd[i] == "review_fix") bf++
        }
        at = 0; af = 0
        split("", a_seen)
        for (i = pos + 1; i <= n; i++) {
          if (tk[i] == "") continue
          if (!a_seen[tk[i]]) {
            if (at >= win) continue
            a_seen[tk[i]] = 1
            at++
          }
          if (kd[i] == "fix_loop" || kd[i] == "gate_fail" || kd[i] == "review_fix") af++
        }
        status = (at >= win && bt > 0 && bf > 0 && (af * bt) >= (bf * at)) ? "REGRESSION_RISK" : (at < win ? "INSUFFICIENT_DATA" : "OK")
        if (status == "OK" && bt > 0 && bf == 0 && af > 0) status = "REGRESSION_RISK"
        printf "%s\034%d\034%d\034%d\034%d\034%s\034%s\n", ts[pos], bt, bf, at, af, status, gp[pos]
      }
    }
  ' "$f")"

  if [[ "$json" -eq 1 ]]; then
    printf '{"window":%d,"evolutions":[' "$window"
    local first=1 ets bt bf at af st gp
    while IFS=$'\034' read -r ets bt bf at af st gp; do
      [[ -z "$ets" ]] && continue
      [[ $first -eq 1 ]] && first=0 || printf ','
      printf '{"ts":%s,"before_tickets":%d,"before_friction":%d,"after_tickets":%d,"after_friction":%d,"status":%s,"gap":%s}' \
        "$(_dw_json_escape "$ets")" "$bt" "$bf" "$at" "$af" \
        "$(_dw_json_escape "$st")" "$(_dw_json_escape "$gp")"
    done <<<"$rows"
    printf ']}\n'
    return 0
  fi

  if [[ -z "$rows" ]]; then
    echo "experience-log: no evolve_applied events in $f"
    return 0
  fi
  printf '%-22s %-14s %-14s %-18s %s\n' "TS" "BEFORE(tk/fr)" "AFTER(tk/fr)" "STATUS" "GAP"
  local ets bt bf at af st gp
  while IFS=$'\034' read -r ets bt bf at af st gp; do
    [[ -z "$ets" ]] && continue
    printf '%-22s %-14s %-14s %-18s %s\n' "$ets" "${bt}/${bf}" "${at}/${af}" "$st" "$gp"
  done <<<"$rows"
}

sub="${1:-}"
shift || true
case "$sub" in
  record) cmd_record "$@" ;;
  summary) cmd_summary "$@" ;;
  budget) cmd_budget "$@" ;;
  anti-regression) cmd_anti_regression "$@" ;;
  *)
    echo "Usage: $(basename "$0") <record|summary|budget|anti-regression> [options]" >&2
    exit 2
    ;;
esac
