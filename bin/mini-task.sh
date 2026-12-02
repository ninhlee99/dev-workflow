#!/usr/bin/env bash
# mini-task.sh — Parallel mini-task routing, atomic packet verification, and worklog merge.
# Pure Bash 3.2+ / POSIX (zero Python). Enforces 5-pillar invariants, Valid/Invalid/Edge/Security
# test matrix, and independent peer-reviewer verification before Coordinator handoff.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"
# shellcheck source=lib/json.sh
source "$SCRIPT_DIR/lib/json.sh"

# _green_pass <text>: 0 when a GREEN result reads as passing. Unticked boxes and
# zero-count failures ("0 failed") are ignored; any other failure word, a non-zero
# failure count or TAP "not ok" rejects; a word-bounded pass/ok is then required.
_green_pass() {
  local v
  v="$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]' | sed -E \
    's/(☐|\[ \])[[:space:]]*(pass(ed)?|fail(ed)?)//g; s/(^|[^0-9])0[[:space:]]+(failed|failing|failures?|errors?)/\1/g')"
  printf '%s' "$v" | grep -qE 'not ok|(^|[^0-9])[1-9][0-9]*[[:space:]]+(failed|failing|failures?|errors?)|(^|[^[:alnum:]])(fail|failed|failing|failure|error|broken)([^[:alnum:]]|$)' && return 1
  printf '%s' "$v" | grep -qE '(^|[^[:alnum:]])(pass|passed|passing|ok|green|exit 0)([^[:alnum:]]|$)' && return 0
  printf '%s' "${1:-}" | grep -qiE '(^|[^0-9])0[[:space:]]+(failed|failures?)([^[:alnum:]]|$)'
}

_placeholder() {
  local v="${1:-}"
  # Pure bash: this runs ~30 times per packet and must not fork.
  v="${v#"${v%%[![:space:]]*}"}"
  v="${v%"${v##*[![:space:]]}"}"
  [[ -z "$v" || "$v" == "…" || "$v" == "..." || "$v" == "TBD" ]] && return 0
  local ere='(^|[[:space:]])<[A-Za-z][A-Za-z0-9_ /|-]*>'
  [[ "$v" =~ $ere ]]
}

_require_int() {
  local name="$1" val="$2"
  [[ "$val" =~ ^[0-9]+$ ]] || { echo "ERROR: $name must be a non-negative integer (got '$val')" >&2; exit 2; }
}

_md_cell() {
  printf '%s' "$1" | tr '\r\n' '  ' | sed -E 's/\|/\\|/g; s/`//g; s/^[[:space:]]+|[[:space:]]+$//g'
}

_field_val() {
  local file="$1" key="$2"
  awk -v k="$key" '
    BEGIN { kl = tolower(k) }
    {
      line = $0
      gsub(/\*\*|`/, "", line)
      pos = index(line, ":")
      if (pos > 0) {
        lhs = substr(line, 1, pos - 1)
        gsub(/^[[:space:]]*([-*][[:space:]]*)?|[[:space:]]+$/, "", lhs)
        if (tolower(lhs) == kl) {
          rhs = substr(line, pos + 1)
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", rhs)
          print rhs
          exit
        }
      }
    }
  ' "$file" 2>/dev/null || true
}

_model_for_host() {
  local tier="$1" host="$2"
  case "$tier" in
    T1-LITE) [[ -n "${DEV_WORKFLOW_MODEL_T1:-}" ]] && { printf '%s\n' "$DEV_WORKFLOW_MODEL_T1"; return; } ;;
    T2-STD)  [[ -n "${DEV_WORKFLOW_MODEL_T2:-}" ]] && { printf '%s\n' "$DEV_WORKFLOW_MODEL_T2"; return; } ;;
    T3-PRO)  [[ -n "${DEV_WORKFLOW_MODEL_T3:-}" ]] && { printf '%s\n' "$DEV_WORKFLOW_MODEL_T3"; return; } ;;
  esac
  case "$host:$tier" in
    agy:T1-LITE)    printf 'flash_lite\n' ;;
    agy:T2-STD)     printf 'flash\n' ;;
    agy:T3-PRO)     printf 'pro\n' ;;
    claude:T1-LITE) printf 'haiku\n' ;;
    claude:T2-STD)  printf 'sonnet\n' ;;
    claude:T3-PRO)  printf 'opus\n' ;;
    # codex/cursor expose no stable tier aliases: inherit the session model unless
    # DEV_WORKFLOW_MODEL_T1..T3 name real ids (never emit invented ones).
    *)              printf 'inherit\n' ;;
  esac
}

cmd_route() {
  local risk="P1" ttype="feature" complexity="med" stage="build" host="auto" retry=0 tasks=1 avg_lines=40 repos=1 json=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --risk|--type|--complexity|--stage|--host|--retry|--tasks|--avg-lines|--repos)
        [[ $# -ge 2 ]] || { echo "ERROR: $1 requires a value" >&2; exit 2; }
        case "$1" in
          --risk) risk="$2" ;;
          --type) ttype="$2" ;;
          --complexity) complexity="$2" ;;
          --stage) stage="$2" ;;
          --host) host="$2" ;;
          --retry) retry="$2" ;;
          --tasks) tasks="$2" ;;
          --avg-lines) avg_lines="$2" ;;
          --repos) repos="$2" ;;
        esac
        shift 2
        ;;
      --json) json=1; shift ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done

  _require_int "--retry" "$retry"
  _require_int "--tasks" "$tasks"
  _require_int "--avg-lines" "$avg_lines"
  _require_int "--repos" "$repos"

  risk="$(printf '%s' "$risk" | tr '[:lower:]' '[:upper:]')"
  ttype="$(printf '%s' "$ttype" | tr '[:upper:]' '[:lower:]')"
  complexity="$(printf '%s' "$complexity" | tr '[:upper:]' '[:lower:]')"
  stage="$(printf '%s' "$stage" | tr '[:upper:]' '[:lower:]')"
  host="$(printf '%s' "$host" | tr '[:upper:]' '[:lower:]')"

  if [[ "$host" == "auto" ]]; then
    if [[ -n "${DEV_WORKFLOW_HOST:-}" ]]; then
      host="$(printf '%s' "$DEV_WORKFLOW_HOST" | tr '[:upper:]' '[:lower:]')"
    # CLAUDECODE alone is also set in IDE terminals; these two are Claude Code tool subprocesses only.
    elif [[ -n "${CLAUDE_CODE_CHILD_SESSION:-}${CLAUDE_CODE_ENTRYPOINT:-}${CLAUDE_CODE:-}${CLAUDE_PROJECT_DIR:-}" ]]; then
      host="claude"
    elif [[ -n "${CURSOR_TRACE_ID:-}${CURSOR_AGENT:-}" ]]; then
      host="cursor"
    elif [[ -n "${ANTIGRAVITY_CLI:-}${AGY_SESSION:-}" ]]; then
      host="agy"
    elif [[ -n "${CODEX_CLI:-}${CODEX_THREAD_ID:-}" ]]; then
      host="codex"
    else
      host="agy"
    fi
  fi

  local tier="T2-STD" reason="standard delivery task"
  if [[ "$risk" == "P0" ]]; then
    tier="T3-PRO"
    reason="P0 high-risk security/money/authz/legacy scope"
  elif [[ "$stage" == "review" || "$stage" == "audit" ]]; then
    if [[ "$risk" == "P1" ]]; then
      tier="T3-PRO"
      reason="independent P1 $stage requires strong reasoning"
    else
      tier="T2-STD"
      reason="independent $risk $stage requires at least T2-STD"
    fi
  elif [[ "$stage" == "mini-review" ]]; then
    if [[ "$complexity" == "high" ]]; then
      tier="T3-PRO"
      reason="independent high-complexity mini-review bug hunt"
    elif [[ "$risk" == "P2" ]]; then
      tier="T1-LITE"
      reason="independent cost-optimal P2 mini-review bug hunt"
    else
      tier="T2-STD"
      reason="independent P1 mini-review bug hunt"
    fi
  elif [[ "$complexity" == "high" ]]; then
    tier="T3-PRO"
    reason="high complexity architecture/root-cause/concurrency"
  elif [[ "$complexity" == "low" ]] && { [[ "$risk" == "P2" ]] || [[ "$ttype" == "refactor" ]] || [[ "$ttype" == "test" ]] || [[ "$ttype" == "docs" ]] || [[ "$stage" == "lookup" || "$stage" == "status" || "$stage" == "fixture" ]]; }; then
    tier="T1-LITE"
    reason="low-complexity bounded task ($ttype/$risk)"
  fi

  if [[ "$retry" -ge 4 && "$tier" == "T1-LITE" ]]; then
    tier="T3-PRO"
    reason="auto-escalated from T1-LITE after retry=$retry"
  elif [[ "$retry" -ge 2 ]]; then
    if [[ "$tier" == "T1-LITE" ]]; then
      tier="T2-STD"
      reason="auto-escalated from T1-LITE after retry=$retry"
    elif [[ "$tier" == "T2-STD" ]]; then
      tier="T3-PRO"
      reason="auto-escalated from T2-STD after retry=$retry"
    fi
  fi

  local model dispatch_mode="solo-inline"
  model="$(_model_for_host "$tier" "$host")"
  if [[ "$repos" -ge 2 ]]; then
    dispatch_mode="parallel-workers"
  elif [[ "$tasks" -gt 1 ]]; then
    if [[ "$avg_lines" -le 15 && "$tasks" -le 4 && "$complexity" == "low" && "$risk" != "P0" ]]; then
      dispatch_mode="micro-batch"
    elif [[ "$tasks" -le 4 && "$avg_lines" -le 45 && "$complexity" != "high" && "$risk" != "P0" ]]; then
      dispatch_mode="solo-inline"
    else
      dispatch_mode="parallel-workers"
    fi
  fi

  if [[ "$json" -eq 1 ]]; then
    printf '{"tier":%s,"host":%s,"model":%s,"dispatch":%s,"reason":%s,"agy":%s,"claude":%s,"codex":%s,"cursor":%s}\n' \
      "$(_dw_json_escape "$tier")" \
      "$(_dw_json_escape "$host")" \
      "$(_dw_json_escape "$model")" \
      "$(_dw_json_escape "$dispatch_mode")" \
      "$(_dw_json_escape "$reason")" \
      "$(_dw_json_escape "$(_model_for_host "$tier" agy)")" \
      "$(_dw_json_escape "$(_model_for_host "$tier" claude)")" \
      "$(_dw_json_escape "$(_model_for_host "$tier" codex)")" \
      "$(_dw_json_escape "$(_model_for_host "$tier" cursor)")"
  else
    printf 'tier=%s host=%s model=%s dispatch=%s reason=%s (agy=%s claude=%s codex=%s cursor=%s)\n' \
      "$tier" "$host" "$model" "$dispatch_mode" "$reason" \
      "$(_model_for_host "$tier" agy)" \
      "$(_model_for_host "$tier" claude)" \
      "$(_model_for_host "$tier" codex)" \
      "$(_model_for_host "$tier" cursor)"
  fi
}

_write_shared_context() {
  local dest="$1" label="$2"
  [[ -f "$dest" ]] && return 0
  if [[ -f "$PLUGIN_DIR/templates/shared-context.md" ]]; then
    DW_TICKET_ID="$label" awk '
      {
        s = $0; out = ""; val = ENVIRON["DW_TICKET_ID"]
        while ((idx = index(s, "[Ticket_ID]")) > 0) {
          out = out substr(s, 1, idx - 1) val
          s = substr(s, idx + 11)
        }
        print out s
      }
    ' "$PLUGIN_DIR/templates/shared-context.md" >"$dest"
  else
    cat >"$dest" <<EOF
# Shared Context Pack: $label

## Invariants (NEVER break across any task or mini-task)
- Rules & Scope: edit Owned files only
- Flow, Logic, Features & UI/UX: preserve existing contracts, callers, state transitions, and UI states

## Frozen contracts
- …

## Target map (exact files + line ranges)
- …

## Verified commands
- Test: …
- Lint/Typecheck: …

## Reused helpers
- …

## Active Wave Peers (for live send_message coordination)

## Shared blackboard (worker discoveries across waves)
EOF
  fi
}

cmd_init() {
  local ticket="${1:-}" project="" project_only=0
  shift || true
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project)
        [[ $# -ge 2 ]] || { echo "ERROR: --project requires a slug" >&2; exit 2; }
        project="$2"; shift 2
        ;;
      --project-only) project_only=1; shift ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done
  [[ -n "$ticket" ]] || { echo "Usage: $(basename "$0") init <Ticket|Epic> [--project <slug>] [--project-only]" >&2; exit 2; }
  if [[ "$project_only" -eq 1 ]]; then
    resolve_project_home "$project"
    mkdir -p "$DEV_WORKFLOW_PROJECT_HOME/epic-map"
    _write_shared_context "$DEV_WORKFLOW_PROJECT_HOME/epic-map/shared-context-$ticket.md" "$ticket"
    printf 'initialized: project_home=%s shared_context=%s/epic-map/shared-context-%s.md\n' \
      "$DEV_WORKFLOW_PROJECT_HOME" "$DEV_WORKFLOW_PROJECT_HOME" "$ticket"
    return 0
  fi
  resolve_worklog_vars "$ticket" "$project" || { echo "ERROR: worklog not found for ticket=$ticket" >&2; exit 2; }
  local wdir="$DEV_WORKFLOW_WORKLOG_DIR"
  mkdir -p "$wdir/mini-tasks"
  _write_shared_context "$wdir/shared-context.md" "$ticket"
  printf 'initialized: worklog=%s mini_tasks=%s/mini-tasks shared_context=%s/shared-context.md\n' \
    "$wdir" "$wdir" "$wdir"
}

# _field_vals <file> <key>...: first value of each "Key: value" line, one per line.
_field_vals() {
  local file="$1" keys
  shift
  keys="$(printf '%s;' "$@")"
  awk -v ks="$keys" '
    BEGIN { n = split(tolower(ks), key, ";") - 1; for (i = 1; i <= n; i++) want[key[i]] = 1 }
    {
      line = $0
      gsub(/\*\*|`/, "", line)
      pos = index(line, ":")
      if (pos > 0) {
        lhs = substr(line, 1, pos - 1)
        gsub(/^[[:space:]]*([-*][[:space:]]*)?|[[:space:]]+$/, "", lhs)
        lhs = tolower(lhs)
        if (lhs in want && !(lhs in val)) {
          rhs = substr(line, pos + 1)
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", rhs)
          val[lhs] = rhs
        }
      }
    }
    END { for (i = 1; i <= n; i++) print val[key[i]] }
  ' "$file" 2>/dev/null || true
}

cmd_verify() {
  local file="${1:-}"
  [[ -n "$file" && -f "$file" ]] || { echo "FAIL: missing mini-task packet: $file" >&2; return 1; }
  local fails=0
  local tid wave tier files test_path ac inv tmatrix seccheck red_cmd red_res why_red green_cmd green_res negctl verdict
  local rev_agent rev_tier rev_diff rev_findings rev_verdict builder_agent
  # One awk pass for all fields, printed in the order asked.
  {
    IFS= read -r tid || true
    IFS= read -r wave || true
    IFS= read -r tier || true
    IFS= read -r files || true
    IFS= read -r test_path || true
    IFS= read -r ac || true
    IFS= read -r inv || true
    IFS= read -r tmatrix || true
    IFS= read -r seccheck || true
    IFS= read -r red_cmd || true
    IFS= read -r red_res || true
    IFS= read -r why_red || true
    IFS= read -r green_cmd || true
    IFS= read -r green_res || true
    IFS= read -r negctl || true
    IFS= read -r builder_agent || true
    IFS= read -r rev_agent || true
    IFS= read -r rev_tier || true
    IFS= read -r rev_diff || true
    IFS= read -r rev_findings || true
    IFS= read -r rev_verdict || true
    IFS= read -r verdict || true
  } < <(_field_vals "$file" \
    "Task ID" \
    "Wave" \
    "Model tier" \
    "Owned files" \
    "Test path" \
    "AC / claim" \
    "Invariants preserved" \
    "Test matrix" \
    "Security check" \
    "RED command" \
    "RED result" \
    "Why RED proves" \
    "GREEN command" \
    "GREEN result" \
    "Negative control" \
    "Builder agent" \
    "Reviewer agent" \
    "Reviewer tier" \
    "Reviewed diff" \
    "Review findings" \
    "Review verdict" \
    "Verdict")

  _placeholder "$tid" && { echo "FAIL [$file]: missing Task ID" >&2; fails=$((fails + 1)); }
  _placeholder "$wave" && { echo "FAIL [$file]: missing Wave" >&2; fails=$((fails + 1)); }
  if _placeholder "$tier" || ! printf '%s' "$tier" | grep -qiE '^(T1-LITE|T2-STD|T3-PRO)([[:space:](]|$)'; then
    echo "FAIL [$file]: Model tier must be T1-LITE, T2-STD, or T3-PRO (got '$tier')" >&2
    fails=$((fails + 1))
  fi
  _placeholder "$files" && { echo "FAIL [$file]: missing Owned files" >&2; fails=$((fails + 1)); }
  _placeholder "$test_path" && { echo "FAIL [$file]: missing Test path" >&2; fails=$((fails + 1)); }
  _placeholder "$ac" && { echo "FAIL [$file]: missing AC / claim" >&2; fails=$((fails + 1)); }
  _placeholder "$inv" && { echo "FAIL [$file]: missing Invariants preserved (rules/flow/logic/features/UI-UX)" >&2; fails=$((fails + 1)); }

  if _placeholder "$tmatrix"; then
    echo "FAIL [$file]: missing Test matrix (valid + invalid + edge + security)" >&2
    fails=$((fails + 1))
  else
    local tm_lc
    tm_lc="$(printf '%s' "$tmatrix" | tr '[:upper:]' '[:lower:]')"
    # Word-bounded: a bare 'valid' substring also matches 'invalid', and 'edge' matches 'knowledge'.
    if ! printf '%s' "$tm_lc" | grep -qE '(^|[^[:alnum:]])valid([^[:alnum:]]|$)' || \
       ! printf '%s' "$tm_lc" | grep -qE '(^|[^[:alnum:]])invalid([^[:alnum:]]|$)' || \
       ! printf '%s' "$tm_lc" | grep -qE '(^|[^[:alnum:]])edge([^[:alnum:]]|$)' || \
       ! printf '%s' "$tm_lc" | grep -qE '(^|[^[:alnum:]])security([^[:alnum:]]|$)'; then
      echo "FAIL [$file]: Test matrix must cover valid, invalid, edge, and security cases (got '$tmatrix')" >&2
      fails=$((fails + 1))
    fi
    # Reject a zero count, a non-zero failed/skipped/todo count, or a status word
    # right after a case (`edge: TODO`). Prose like "rejects failed login" is fine.
    if printf '%s' "$tm_lc" | grep -qE '(valid|invalid|edge|security)[[:space:]]*[:=]?[[:space:]]*(0([^0-9]|$)|(todo|tbd|skip(ped)?|fail(ed|ing)?|pending)([^[:alnum:]]|$))|[:=][[:space:]]*[0-9]+[[:space:]]+(failed|failing|skipped|todo|pending)([^[:alnum:]]|$)|(^|[^0-9])[1-9][0-9]*[[:space:]]+(failed|failing|failures?|skipped)([^[:alnum:]]|$)'; then
      echo "FAIL [$file]: Test matrix has a zero, failed, skipped or todo case" >&2
      fails=$((fails + 1))
    fi
  fi

  if _placeholder "$seccheck" || printf '%s' "$seccheck" | grep -qiE '(^|[^[:alnum:]])(todo|skip|fail|open|pending)([^[:alnum:]]|$)'; then
    echo "FAIL [$file]: Security check incomplete/failed (got '$seccheck')" >&2
    fails=$((fails + 1))
  fi

  _placeholder "$red_cmd" && { echo "FAIL [$file]: missing RED command" >&2; fails=$((fails + 1)); }
  _placeholder "$red_res" && { echo "FAIL [$file]: missing RED result" >&2; fails=$((fails + 1)); }
  _placeholder "$why_red" && { echo "FAIL [$file]: missing Why RED proves (cannot auto-fabricate)" >&2; fails=$((fails + 1)); }
  _placeholder "$green_cmd" && { echo "FAIL [$file]: missing GREEN command" >&2; fails=$((fails + 1)); }
  if _placeholder "$green_res" || ! _green_pass "$green_res"; then
    echo "FAIL [$file]: GREEN result must record PASS" >&2
    fails=$((fails + 1))
  fi
  # Required with real proof (not N/A) when the owning worklog is P0/P1
  # (mini-tasks/../INDEX.md); otherwise optional, but once present it must be filled.
  local pkt_risk="" pkt_index
  pkt_index="$(cd "$(dirname "$file")/.." 2>/dev/null && pwd)/INDEX.md"
  if [[ -f "$pkt_index" ]] && grep -qE '(☑|\[[xX]\])[[:space:]]*P[01]([^0-9[:alnum:]]|$)' "$pkt_index"; then
    pkt_risk="P0/P1"
  fi
  if [[ -n "$pkt_risk" ]]; then
    if _placeholder "$negctl" || printf '%s' "$negctl" | grep -qiE '^(n/?a|none|not recorded)([^[:alnum:]]|$)'; then
      echo "FAIL [$file]: $pkt_risk ticket requires a Negative control (guard removed -> RED -> restored -> GREEN), got '$negctl'" >&2
      fails=$((fails + 1))
    fi
  elif grep -qiE '^[-*[:space:]]*\*{0,2}Negative control' "$file" && _placeholder "$negctl"; then
    echo "FAIL [$file]: Negative control left as placeholder (record guard-removed RED, or N/A for P2)" >&2
    fails=$((fails + 1))
  fi
  if _placeholder "$rev_agent" || printf '%s' "$rev_agent" | grep -qiE '^(self|same|same-agent|builder)$|self-review'; then
    echo "FAIL [$file]: Reviewer agent must be an independent agent (got '$rev_agent')" >&2
    fails=$((fails + 1))
  fi
  if ! _placeholder "$builder_agent" && ! _placeholder "$rev_agent" && \
     [[ "$(printf '%s' "$builder_agent" | tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')" == \
        "$(printf '%s' "$rev_agent" | tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')" ]]; then
    echo "FAIL [$file]: Reviewer agent is the Builder agent ('$rev_agent') — review must be independent" >&2
    fails=$((fails + 1))
  fi
  if _placeholder "$rev_tier" || ! printf '%s' "$rev_tier" | grep -qiE '^(T1-LITE|T2-STD|T3-PRO)([[:space:](]|$)'; then
    echo "FAIL [$file]: Reviewer tier must be T1-LITE, T2-STD, or T3-PRO (got '$rev_tier')" >&2
    fails=$((fails + 1))
  fi
  _placeholder "$rev_diff" && { echo "FAIL [$file]: missing Reviewed diff" >&2; fails=$((fails + 1)); }
  _placeholder "$rev_findings" && { echo "FAIL [$file]: missing Review findings (write 'none' if clean)" >&2; fails=$((fails + 1)); }
  # Every ;-separated clause is checked: "no OPEN P0; P1 remains open" must fail.
  local open_finding_hit
  open_finding_hit="$(printf '%s' "$rev_findings" | awk '
    {
      n = split($0, parts, /[;,\n]+/)
      for (i = 1; i <= n; i++) {
        p = tolower(parts[i])
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", p)
        if (p == "") continue
        # P2 follow-up nits do not block mini-task handoff unless paired with P0/P1/drift/regression.
        if (p ~ /^p2([[:space:]:(-]|$)/ && p !~ /(^|[^[:alnum:]])(p0|p1|drift|regression)([^[:alnum:]]|$)/) {
          continue
        }
        if (p ~ /(still|remains)[[:space:]]+open/ || p ~ /(^|[^[:alnum:]])unfixed([^[:alnum:]]|$)/) {
          print "bad"; exit
        }
        if (p ~ /(^|[^[:alnum:]])(open|drift|regression|fail)([^[:alnum:]]|$)/ &&
            p !~ /(^|[^[:alnum:]])(fixed|resolved|closed|none|zero|no)([^[:alnum:]]|$)/) {
          print "bad"; exit
        }
      }
    }
  ')"
  if [[ "$open_finding_hit" == "bad" ]]; then
    echo "FAIL [$file]: Review findings contain unresolved OPEN/DRIFT/REGRESSION/FAIL item" >&2
    fails=$((fails + 1))
  fi
  if ! printf '%s' "$rev_verdict" | grep -qiE '^(☑[[:space:]]*|\[[xX]\][[:space:]]*)?PASS([[:space:]]|$)'; then
    echo "FAIL [$file]: Review verdict must be PASS before handoff (got '$rev_verdict')" >&2
    fails=$((fails + 1))
  fi
  if ! printf '%s' "$verdict" | grep -qiE '^(☑[[:space:]]*|\[[xX]\][[:space:]]*)?PASS([[:space:]]|$)'; then
    echo "FAIL [$file]: Verdict must be PASS (got '$verdict')" >&2
    fails=$((fails + 1))
  fi

  local checked unchecked
  checked="$(grep -cE '^[[:space:]]*(-[[:space:]]*\[[xX]\]|☑)' "$file" || true)"
  unchecked="$(grep -cE '^[[:space:]]*(-[[:space:]]*\[[[:space:]]\]|☐)' "$file" || true)"
  checked="${checked:-0}"
  unchecked="${unchecked:-0}"
  if [[ "$checked" -lt 6 ]]; then
    echo "FAIL [$file]: mini-checklist requires >= 6 checked items (rules/logic/flow/UI/security/peer-review, found $checked)" >&2
    fails=$((fails + 1))
  fi
  if [[ "$unchecked" -gt 0 ]]; then
    echo "FAIL [$file]: mini-checklist still has $unchecked unchecked item(s)" >&2
    fails=$((fails + 1))
  fi

  [[ "$fails" -eq 0 ]] || return 1
  printf 'PASS: %s (%s, wave=%s, tier=%s)\n' "$tid" "$(basename "$file")" "$wave" "$tier"
}

cmd_verify_dir() {
  local dir="${1:-}"
  [[ -n "$dir" && -d "$dir" ]] || { echo "FAIL: missing mini-tasks dir: $dir" >&2; exit 1; }
  local count=0 f fails=0 tmp_owners
  tmp_owners="$(mktemp)"
  trap 'rm -f "${tmp_owners:-}"; shopt -u nullglob' RETURN
  shopt -s nullglob
  for f in "$dir"/*.md; do
    count=$((count + 1))
    if ! cmd_verify "$f"; then
      fails=$((fails + 1))
    fi
    local tid wave files path
    tid="$(_field_val "$f" "Task ID")"
    wave="$(_field_val "$f" "Wave")"
    files="$(_field_val "$f" "Owned files")"
    if grep -qF "ID:${tid}"$'\t' "$tmp_owners"; then
      echo "FAIL [$f]: duplicate Task ID '$tid'" >&2
      fails=$((fails + 1))
    fi
    printf 'ID:%s\t%s\n' "$tid" "$f" >>"$tmp_owners"
    while IFS= read -r path; do
      path="$(printf '%s' "$path" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g; s/`//g; s/#L[0-9]+(-L?[0-9]+)?$//; s/^\.\///; s/\/+/\//g')"
      [[ -z "$path" ]] && continue
      path="${path%/}"
      # Same-wave conflict: identical path, or one path is a directory prefix of the other
      # (src/auth/ vs src/auth/login.ts).
      local clash
      clash="$(awk -F'\t' -v w="OWN:${wave}" -v p="$path" '
        $1 == w && ($2 == p || index(p, $2 "/") == 1 || index($2, p "/") == 1) { print $2; exit }
      ' "$tmp_owners")"
      if [[ -n "$clash" ]]; then
        echo "FAIL [$f]: same-wave file ownership conflict on wave=$wave file=$path (overlaps $clash)" >&2
        fails=$((fails + 1))
      fi
      printf 'OWN:%s\t%s\t%s\n' "$wave" "$path" "$tid" >>"$tmp_owners"
    done < <(printf '%s\n' "$files" | tr ',' '\n')
  done
  shopt -u nullglob

  if [[ "$count" -eq 0 ]]; then
    echo "FAIL: no mini-task packets in $dir" >&2
    return 1
  fi
  [[ "$fails" -eq 0 ]] || return 1
  printf 'PASS: %d mini-task packet(s) verified cleanly\n' "$count"
}

cmd_merge() {
  local ticket="${1:-}" project="" sha=""
  shift || true
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project)
        [[ $# -ge 2 ]] || { echo "ERROR: --project requires a slug" >&2; exit 2; }
        project="$2"; shift 2
        ;;
      --sha)
        [[ $# -ge 2 ]] || { echo "ERROR: --sha requires a commit hash" >&2; exit 2; }
        sha="$2"; shift 2
        ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done
  [[ -n "$ticket" ]] || { echo "Usage: $(basename "$0") merge <Ticket> [--project <slug>] [--sha <sha>]" >&2; exit 2; }
  resolve_worklog_vars "$ticket" "$project" || { echo "ERROR: worklog not found for ticket=$ticket" >&2; exit 2; }
  local wdir="$DEV_WORKFLOW_WORKLOG_DIR"
  local mt_dir="$wdir/mini-tasks"
  cmd_verify_dir "$mt_dir"

  local impl="$wdir/05-impl-log.md"
  if [[ ! -f "$impl" ]]; then
    if [[ -f "$PLUGIN_DIR/templates/05-impl-log.md" ]]; then
      cp "$PLUGIN_DIR/templates/05-impl-log.md" "$impl"
    else
      printf '# 05 Impl log: %s\n\n## Slice log\n\n## Coverage map (claim / AC ↔ test)\n\n| ID (AC/NEG/PERM/EDGE/C-xx) | Test path | Command | Result |\n|---|---|---|---|\n' "$ticket" >"$impl"
    fi
  fi

  if [[ -n "$sha" ]]; then
    if grep -q '^\- \*\*Commit SHA' "$impl"; then
      DW_SHA="$sha" awk '
        /^\- \*\*Commit SHA/ { print "- **Commit SHA (at last PASS):** " ENVIRON["DW_SHA"]; next }
        { print }
      ' "$impl" >"$impl.tmp" && mv "$impl.tmp" "$impl"
    elif grep -qE '^\|[[:space:]]*Commit SHA[[:space:]]*\|' "$impl"; then
      DW_SHA="$sha" awk '
        /^\|[[:space:]]*Commit SHA[[:space:]]*\|/ { print "| Commit SHA | " ENVIRON["DW_SHA"] " |"; next }
        { print }
      ' "$impl" >"$impl.tmp" && mv "$impl.tmp" "$impl"
    fi
  fi

  local f tid ac inv tmatrix seccheck files test_path green_cmd green_res negctl red_cmd red_res why_red disc rev_agent rev_tier rev_findings rev_verdict slice_block cov_row merged=0
  local all_slices="" all_cov="" stale_tids=""
  shopt -s nullglob
  for f in "$mt_dir"/*.md; do
    tid="$(_field_val "$f" "Task ID")"
    ac="$(_field_val "$f" "AC / claim")"
    inv="$(_field_val "$f" "Invariants preserved")"
    tmatrix="$(_field_val "$f" "Test matrix")"
    seccheck="$(_field_val "$f" "Security check")"
    files="$(_field_val "$f" "Owned files")"
    test_path="$(_field_val "$f" "Test path")"
    red_cmd="$(_field_val "$f" "RED command")"
    red_res="$(_field_val "$f" "RED result")"
    why_red="$(_field_val "$f" "Why RED proves")"
    green_cmd="$(_field_val "$f" "GREEN command")"
    green_res="$(_field_val "$f" "GREEN result")"
    negctl="$(_field_val "$f" "Negative control")"
    [[ -n "$negctl" ]] || negctl="not recorded"
    rev_agent="$(_field_val "$f" "Reviewer agent")"
    rev_tier="$(_field_val "$f" "Reviewer tier")"
    rev_findings="$(_field_val "$f" "Review findings")"
    rev_verdict="$(_field_val "$f" "Review verdict")"
    disc="$(_field_val "$f" "Shared discovery")"

    stale_tids="${stale_tids}${tid}"$'\n'
    slice_block="$(cat <<EOF

### Slice $tid — ($ac)
- **Files:** $files
- **Invariants:** $inv
- **Test matrix:** $tmatrix
- **Security check:** $seccheck
- **Tests added/changed:** $test_path
- **RED command + failure excerpt:** \`$red_cmd\` — $red_res
- **Why RED proves the missing behavior:** $why_red
- **Command:** \`$green_cmd\`
- **GREEN result:** ☑ PASS — $green_res
- **Negative control (P0/P1):** $negctl
- **Peer review:** $rev_agent ($rev_tier) — $rev_verdict (findings: $rev_findings)
EOF
)"
    all_slices="${all_slices}${slice_block}"$'\n'
    cov_row="| $(_md_cell "$ac") ($(_md_cell "$tid")) | \`$(_md_cell "$test_path")\` | \`$(_md_cell "$green_cmd")\` | ☑ PASS |"
    all_cov="${all_cov}${cov_row}"$'\n'
    merged=$((merged + 1))

    if ! _placeholder "$disc" && ! printf '%s' "$disc" | grep -qiE '^(none|n/a)$'; then
      local ctx="$wdir/shared-context.md"
      if [[ -f "$ctx" ]] && ! grep -qF -- "- [$tid] $disc" "$ctx"; then
        local ctx_lines
        ctx_lines="$(wc -l < "$ctx" | tr -d ' ')"
        if [[ "${ctx_lines:-0}" -lt 120 ]]; then
          if grep -q '^## Shared blackboard' "$ctx"; then
            DW_DISC="- [$tid] $disc" awk '
              /^## Shared blackboard/ { in_bb = 1; print; next }
              in_bb && /^## / && !added { print ENVIRON["DW_DISC"]; print ""; added = 1; in_bb = 0 }
              { print }
              END { if (in_bb && !added) print ENVIRON["DW_DISC"] }
            ' "$ctx" >"$ctx.tmp" && mv "$ctx.tmp" "$ctx"
          else
            printf -- '- [%s] %s\n' "$tid" "$disc" >>"$ctx"
          fi
        else
          local bb="$wdir/shared-blackboard.md"
          [[ -f "$bb" ]] || printf '# Shared Blackboard (overflow): %s\n\n' "$ticket" >"$bb"
          if ! grep -qF -- "- [$tid] $disc" "$bb"; then
            printf -- '- [%s] %s\n' "$tid" "$disc" >>"$bb"
          fi
        fi
      fi
    fi
  done
  shopt -u nullglob

  if [[ "$merged" -gt 0 ]]; then
    local has_sl=0 has_cov=0
    grep -q '^## Slice log' "$impl" && has_sl=1
    grep -q '^## Coverage map' "$impl" && has_cov=1
    DW_TIDS="$stale_tids" DW_SLICES="${all_slices%$'\n'}" DW_COVS="${all_cov%$'\n'}" \
      DW_HAS_SL="$has_sl" DW_HAS_COV="$has_cov" awk '
      BEGIN {
        n = split(ENVIRON["DW_TIDS"], arr, "\n")
        for (i = 1; i <= n; i++) if (arr[i] != "") tids[arr[i]] = 1
        in_sl = 0; in_cov = 0; skip = 0; skip_tpl = 0; added_sl = 0; added_cov = 0
      }
      /^### Slice / {
        # Check if this slice belongs to any re-merged Task ID
        rest = substr($0, 11)
        sp = index(rest, " ")
        tid = (sp > 0 ? substr(rest, 1, sp - 1) : rest)
        if (tid in tids) { skip = 1; next }
      }
      skip && /^###?[[:space:]]/ { skip = 0 }
      skip { next }
      /^\|/ {
        drop_row = 0
        for (t in tids) if (index($0, "(" t ") |") > 0) { drop_row = 1; break }
        if (drop_row) next
      }
      /^## Slice log/ { in_sl = 1; print; next }
      in_sl && /^### Slice \[n\]/ { skip_tpl = 1; next }
      skip_tpl && /^- / { next }
      skip_tpl && /^[[:space:]]*$/ { next }
      skip_tpl { skip_tpl = 0 }
      in_sl && /^## / && !added_sl {
        print ENVIRON["DW_SLICES"]; print ""; added_sl = 1; in_sl = 0
      }
      /^## Coverage map/ {
        if (ENVIRON["DW_HAS_SL"] == "0" && !added_sl) {
          print "## Slice log"; print ENVIRON["DW_SLICES"]; print ""; added_sl = 1
        }
        in_cov = 1; print; next
      }
      in_cov && /^## / && !added_cov {
        print ENVIRON["DW_COVS"]; print ""; added_cov = 1; in_cov = 0
      }
      in_cov && /^\| AC-01 \|[[:space:]]*\|/ { next }
      { print }
      END {
        if (in_sl && !added_sl) { print ENVIRON["DW_SLICES"]; added_sl = 1 }
        if (!added_sl && ENVIRON["DW_HAS_SL"] == "0" && ENVIRON["DW_HAS_COV"] == "0") {
          print ENVIRON["DW_SLICES"]
        }
        if (in_cov && !added_cov) { print ENVIRON["DW_COVS"] }
      }
    ' "$impl" >"$impl.tmp" && mv "$impl.tmp" "$impl"
  fi

  printf 'MERGED: %d mini-task packet(s) into %s\n' "$merged" "$impl"
}

cmd_dag_check() {
  local file="${1:-}"
  [[ -n "$file" && -f "$file" ]] || { echo "FAIL: missing plan or epic-map file: $file" >&2; exit 2; }
  local err
  err="$(awk -F'|' '
      { gsub(/\\\|/, "/") }
    function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); gsub(/`/, "", s); return s }
    /^#+[[:space:]]/ { hdr = 0; id_col = 0; wave_col = 0; dep_col = 0; next }
    $0 ~ /^\|/ && !hdr {
      id_col = 0; wave_col = 0; dep_col = 0
      for (i = 1; i <= NF; i++) {
        h = tolower(trim($i))
        if (h == "#" || h == "id" || h ~ /child|ticket/) id_col = i
        if (h == "wave") wave_col = i
        if (h ~ /depends on|blocked by/) dep_col = i
      }
      if (id_col && dep_col) { hdr = 1; next }
    }
    hdr && $0 ~ /^\|/ && $0 !~ /^\|([[:space:]:-]+\|)+[[:space:]]*$/ {
      tid = trim($id_col)
      if (tid == "" || tid == "…" || tid == "...") next
      if (tid in seen_id) { print "FAIL: duplicate task/child id: " tid; errs++; next }
      seen_id[tid] = 1
      order[++n] = tid
      w = wave_col ? trim($wave_col) : ""
      if (w ~ /^[0-9]+$/) wave[tid] = w + 0
      deps[tid] = trim($dep_col)
    }
    END {
      for (k = 1; k <= n; k++) {
        u = order[k]
        raw = deps[u]
        if (raw == "" || raw == "—" || raw == "-" || tolower(raw) ~ /^none$|^n\/?a$/) continue
        m = split(raw, arr, /[,;[:space:]]+/)
        for (j = 1; j <= m; j++) {
          v = trim(arr[j])
          if (v == "" || v == "—" || v == "-") continue
          if (v == u) { print "FAIL: self-dependency on " u; errs++; continue }
          if (!(v in seen_id)) { print "FAIL: " u " depends on unknown id " v; errs++; continue }
          adj[u, ++deg[u]] = v
          if ((u in wave) && (v in wave) && wave[u] <= wave[v]) {
            print "FAIL: wave order violation: " u " (Wave " wave[u] ") depends on " v " (Wave " wave[v] ")"
            errs++
          }
        }
      }
      # Iterative DFS cycle detection using explicit stack (POSIX awk safe)
      for (k = 1; k <= n; k++) {
        root = order[k]
        if (state[root] == 2) continue
        sp = 1; stk[1] = root; idx[1] = 1; state[root] = 1
        while (sp > 0) {
          cur = stk[sp]
          if (idx[sp] <= deg[cur]) {
            nxt = adj[cur, idx[sp]++]
            if (state[nxt] == 1) {
              print "FAIL: dependency cycle involving " cur " -> " nxt
              errs++
            } else if (state[nxt] == 0) {
              state[nxt] = 1
              sp++; stk[sp] = nxt; idx[sp] = 1
            }
          } else {
            state[cur] = 2
            sp--
          }
        }
      }
      if (n == 0) {
        print "FAIL: no DAG table found (requires ID/# and Depends on/Blocked by columns)"
        errs++
      } else if (errs == 0) {
        print "PASS: DAG valid (" n " node(s), 0 cycles)"
      }
    }
  ' "$file")"
  printf '%s\n' "$err"
  if printf '%s\n' "$err" | grep -q '^FAIL:'; then
    return 1
  fi
  return 0
}

cmd_peers() {
  local ticket="${1:-}" project="" wave="" entry="" clear=0
  shift || true
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project) [[ $# -ge 2 ]] || { echo "ERROR: --project requires a slug" >&2; exit 2; }; project="$2"; shift 2 ;;
      --wave)    [[ $# -ge 2 ]] || { echo "ERROR: --wave requires a value" >&2; exit 2; }; wave="$2"; shift 2 ;;
      --entry)   [[ $# -ge 2 ]] || { echo "ERROR: --entry requires a value" >&2; exit 2; }; entry="$2"; shift 2 ;;
      --clear)   clear=1; shift ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done
  [[ -n "$ticket" ]] || { echo "Usage: $(basename "$0") peers <Ticket> [--project <slug>] [--wave N --entry \"MT-ID|agent-id|role|files\"] [--clear]" >&2; exit 2; }
  resolve_worklog_vars "$ticket" "$project" || { echo "ERROR: worklog not found for ticket=$ticket" >&2; exit 2; }
  local sc="$DEV_WORKFLOW_WORKLOG_DIR/shared-context.md"
  if [[ ! -f "$sc" ]]; then
    mkdir -p "$DEV_WORKFLOW_WORKLOG_DIR/mini-tasks"
    _write_shared_context "$sc" "$ticket"
  fi
  if ! grep -q '^## Active Wave Peers' "$sc"; then
    printf '\n## Active Wave Peers (for live `send_message` coordination)\n' >>"$sc"
  fi

  if [[ "$clear" -eq 1 ]]; then
    awk '
      /^## Active Wave Peers/ { print; in_p=1; next }
      /^##[[:space:]]/ && in_p { in_p=0 }
      in_p && /^- / { next }
      { print }
    ' "$sc" >"$sc.tmp" && mv "$sc.tmp" "$sc"
    printf 'cleared peers: %s\n' "$sc"
    return 0
  fi

  [[ -n "$entry" ]] || { echo "ERROR: --entry or --clear required" >&2; exit 2; }
  local line="- Wave ${wave:-1} | ${entry}"
  if ! grep -qxF -- "$line" "$sc"; then
    DW_PEER_LINE="$line" awk '
      /^## Active Wave Peers/ { print; print ENVIRON["DW_PEER_LINE"]; added=1; next }
      { print }
      END { if (!added) print ENVIRON["DW_PEER_LINE"] }
    ' "$sc" >"$sc.tmp" && mv "$sc.tmp" "$sc"
  fi
  printf 'registered peer: %s\n' "$line"
}

sub="${1:-}"
shift || true
case "$sub" in
  route)      cmd_route "$@" ;;
  init)       cmd_init "$@" ;;
  peers)      cmd_peers "$@" ;;
  verify)     cmd_verify "$@" ;;
  verify-dir) cmd_verify_dir "$@" ;;
  merge)      cmd_merge "$@" ;;
  dag-check)  cmd_dag_check "$@" ;;
  *)
    echo "Usage: $(basename "$0") <route|init|peers|verify|verify-dir|merge|dag-check> [args]" >&2
    exit 2
    ;;
esac
