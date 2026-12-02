#!/usr/bin/env bash
# PreToolUse hook for run_command: fail-open fast guard on git commit/push
# when inside an active dev-workflow repo with failing gates or OPEN P0/P1.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"
# shellcheck source=lib/json.sh
source "$SCRIPT_DIR/lib/json.sh"
# shellcheck source=lib/trivial.sh
source "$SCRIPT_DIR/lib/trivial.sh"
# shellcheck source=lib/secrets.sh
source "$SCRIPT_DIR/lib/secrets.sh"

payload="$(cat || true)"

# Claude Code sends hook_event_name/tool_input; Antigravity sends toolCall.
# Claude Code: pass-through is `{}` (never permissionDecision "allow": the Bash
# matcher would then auto-approve every shell command past the user's rules), and
# a prompt is hookSpecificOutput.permissionDecision "ask". Top-level
# {"decision":"ask"} is ignored there.
DW_HOOK_HOST="agy"
if printf '%s' "$payload" | grep -qE '"(hook_event_name|tool_input)"[[:space:]]*:'; then
  DW_HOOK_HOST="claude"
fi
allow_out() {
  if [[ "$DW_HOOK_HOST" == "claude" ]]; then printf '{}\n'; else printf '{"decision":"allow"}\n'; fi
  exit 0
}
ask_out() {
  if [[ "$DW_HOOK_HOST" == "claude" ]]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":%s}}\n' "$(_dw_json_escape "$1")"
  else
    printf '{"decision":"ask","reason":%s}\n' "$(_dw_json_escape "$1")"
  fi
  exit 0
}

[[ -n "$payload" ]] || allow_out

cmd="$(_dw_json_first_str "$payload" "CommandLine")"
if [[ -z "$cmd" ]]; then
  cmd="$(_dw_json_first_str "$payload" "command")"
fi
cwd="$(_dw_json_first_str "$payload" "cwd")"

# Quote-aware parser: inspects all unquoted shell segments, skips env/wrapper prefixes,
# handles /usr/bin/git + git -C <dir>, and prioritizes push (G8) over commit (G7).
_extract_git_info() {
  printf '%s' "$1" | awk '
    # Split a shell string on unquoted ; newline && || | and append to segs[].
    function split_segs(s,    n, i, c, nxt, in_sq, in_dq, seg) {
      n = length(s); in_sq = 0; in_dq = 0; seg = ""
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        nxt = (i < n ? substr(s, i+1, 1) : "")
        if (!in_sq && c == "\\") { seg = seg c nxt; i++; continue }
        if (c == "\047" && !in_dq) { in_sq = !in_sq; seg = seg c; continue }
        if (c == "\"" && !in_sq) { in_dq = !in_dq; seg = seg c; continue }
        if (!in_sq && !in_dq) {
          if (c == ";" || c == "\n") { sc++; segs[sc] = seg; seg = ""; continue }
          if ((c == "&" && nxt == "&") || (c == "|" && nxt == "|")) {
            sc++; segs[sc] = seg; seg = ""; i++; continue
          }
          if (c == "|") { sc++; segs[sc] = seg; seg = ""; continue }
        }
        seg = seg c
      }
      if (seg != "") { sc++; segs[sc] = seg }
    }
    BEGIN { has_commit = 0; commit_c = ""; commit_all = 0; has_push = 0; push_c = "" }
    {
      sc = 0
      split_segs($0)

      for (idx = 1; idx <= sc; idx++) {
        seg = segs[idx]
        # Tokenize segment preserving quotes for clean stripping
        tc = 0; tok_in_sq = 0; tok_in_dq = 0; cur = ""; has_tok = 0
        m = length(seg)
        for (i = 1; i <= m; i++) {
          c = substr(seg, i, 1)
          nxt = (i < m ? substr(seg, i+1, 1) : "")
          if (!tok_in_sq && c == "\\") { cur = cur nxt; has_tok = 1; i++; continue }
          if (c == "\047" && !tok_in_dq) { tok_in_sq = !tok_in_sq; has_tok = 1; continue }
          if (c == "\"" && !tok_in_sq) { tok_in_dq = !tok_in_dq; has_tok = 1; continue }
          if (!tok_in_sq && !tok_in_dq && (c == " " || c == "\t")) {
            if (has_tok) { tc++; tok[tc] = cur; cur = ""; has_tok = 0 }
          } else {
            cur = cur c; has_tok = 1
          }
        }
        if (has_tok) { tc++; tok[tc] = cur }

        j = 1
        while (j <= tc) {
          t = tok[j]
          if (t ~ /^[A-Za-z_][A-Za-z0-9_]*=.*/ || t == "env" || t == "command" || t == "rtk" || t == "bypass" || t == "sudo" || t == "nohup" || t == "time" || t == "nice") {
            j++; continue
          }
          if (t == "timeout" && j + 1 <= tc && tok[j+1] ~ /^[0-9]+([smhd]?)$/) {
            j += 2; continue
          }
          break
        }
        if (j > tc) continue
        cmd_bin = tok[j]
        sub(/^.*\//, "", cmd_bin)
        if ((cmd_bin == "sh" || cmd_bin == "bash" || cmd_bin == "zsh") && j + 2 <= tc && (tok[j+1] == "-c" || tok[j+1] == "-lc")) {
          split_segs(tok[j+2])
          continue
        }
        if (cmd_bin != "git") continue

        cdir = ""
        k = j + 1
        while (k <= tc) {
          t = tok[k]
          if (t == "-C" && k + 1 <= tc) { cdir = tok[k+1]; k += 2; continue }
          if (t ~ /^-C.+/) { cdir = substr(t, 3); k++; continue }
          if (t == "-c" || t == "--git-dir" || t == "--work-tree" || t == "--namespace" || t == "--exec-path") {
            k += 2; continue
          }
          if (t ~ /^-/) { k++; continue }
          if (t == "push") { has_push = 1; push_c = cdir; break }
          if (t == "commit") {
            has_commit = 1; commit_c = cdir
            # -a/--all only counts as a flag of this commit segment; option values
            # (-m "fix all", -F file, --author x) are skipped, `--` ends options.
            for (q = k + 1; q <= tc; q++) {
              a = tok[q]
              if (a == "--") break
              if (a == "-m" || a == "-F" || a == "-C" || a == "-c" || a == "-t" || a == "--message" || a == "--file" || a == "--author" || a == "--date" || a == "--template" || a == "--fixup" || a == "--squash" || a == "--reuse-message" || a == "--reedit-message") { q++; continue }
              if (a == "--all") { commit_all = 1; continue }
              if (a ~ /^-[A-Za-z]+$/) {
                # Short cluster: flags up to the first value-taking letter (-am msg is -a).
                cl = substr(a, 2)
                for (r = 1; r <= length(cl); r++) {
                  ch = substr(cl, r, 1)
                  if (ch == "a") commit_all = 1
                  if (ch ~ /[mFCct]/) break
                }
              }
            }
          }
          break
        }
      }
      if (has_commit || has_push) print has_commit "\t" commit_c "\t" commit_all "\t" has_push "\t" push_c
    }
  '
}

info="$(_extract_git_info "$cmd" || true)"
[[ -n "$info" ]] || allow_out
# Fields are tab-separated and cdir fields may be empty: split by hand, since
# `read` with IFS=$'\t' would collapse empty fields.
has_commit="${info%%$'\t'*}"; rest="${info#*$'\t'}"
commit_c="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"
commit_all="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"
has_push="${rest%%$'\t'*}"
push_c="${rest#*$'\t'}"
[[ "$has_commit" == "1" ]] || has_commit=0
[[ "$commit_all" == "1" ]] || commit_all=0
[[ "$has_push" == "1" ]] || has_push=0
[[ "$has_commit" -eq 1 || "$has_push" -eq 1 ]] || allow_out

if [[ -n "$cwd" && -d "$cwd" ]]; then
  cd "$cwd"
fi
base_pwd="$PWD"

export DEV_WORKFLOW_PLUGIN="$PLUGIN_DIR"
export DEV_WORKFLOW_TELEMETRY=0

_is_trivial_p2() {
  local wl="$1"
  [[ -f "$wl/INDEX.md" ]] && \
    grep -qE '☑[[:space:]]*P2|\[[xX]\][[:space:]]*P2' "$wl/INDEX.md" 2>/dev/null && \
    dw_index_is_trivial "$wl/INDEX.md"
}

if [[ "$has_push" -eq 1 ]]; then
  cd "$base_pwd"
  if [[ -n "$push_c" && -d "$push_c" ]]; then
    cd "$push_c"
  fi
  if resolve_ticket_worklog_from_cwd && [[ -d "$DEV_WORKFLOW_WORKLOG_DIR" ]]; then
    ticket="$DEV_WORKFLOW_TICKET_RESOLVED"
    worklog="$DEV_WORKFLOW_WORKLOG_DIR"
    if ! _is_trivial_p2 "$worklog"; then
      if ! "$SCRIPT_DIR/check-gates.sh" "$ticket" --project "$DEV_WORKFLOW_PROJECT_SLUG_RESOLVED" --min G8 --strict >/dev/null 2>&1; then
        ask_out "dev-workflow: Ticket $ticket has not passed strict gate G8 (tests + clean git HEAD SHA) yet. Run /dev-workflow:check $ticket G8 --strict first, or confirm push anyway."
      fi
    fi
  fi
fi

if [[ "$has_commit" -eq 1 ]]; then
  cd "$base_pwd"
  if [[ -n "$commit_c" && -d "$commit_c" ]]; then
    cd "$commit_c"
  fi
  if resolve_ticket_worklog_from_cwd && [[ -d "$DEV_WORKFLOW_WORKLOG_DIR" ]]; then
    ticket="$DEV_WORKFLOW_TICKET_RESOLVED"
    worklog="$DEV_WORKFLOW_WORKLOG_DIR"

    # Secret scan runs for every lane (Trivial included). `commit -a/--all` also
    # commits tracked unstaged edits, so scan those too.
    staged_diff="$(git diff --cached -U0 2>/dev/null || true)"
    if [[ "$commit_all" == "1" ]]; then
      staged_diff="$staged_diff
$(git diff -U0 2>/dev/null || true)"
    fi
    # Same carve-out as diff-hygiene.sh: in this plugin's own repo, the checker
    # sources, suites and fixtures quote the secret patterns on purpose.
    repo_top="$(git rev-parse --show-toplevel 2>/dev/null || true)"
    if [[ -n "$repo_top" && "$(cd "$repo_top" && pwd -P)" == "$(cd "$PLUGIN_DIR" && pwd -P)" ]]; then
      staged_diff="$(printf '%s\n' "$staged_diff" | awk '
        /^\+\+\+ / { skip = ($0 ~ /(^|\/)(bin\/(check-gates|hook-guard|diff-hygiene)\.sh|bin\/lib\/secrets\.sh|tests\/[^\/]+\.sh|fixtures\/.*)$/) }
        !skip { print }
      ')"
    fi
    if [[ -n "$staged_diff" ]] && printf '%s\n' "$staged_diff" | sed -nE 's/^\+([^+]|$)/\1/p' | grep -qE "$DW_SECRET_ERE"; then
      ask_out "dev-workflow: Potential secret/private key detected in the diff being committed for $ticket. Remove/redact before committing, or confirm commit anyway."
    fi

    if ! _is_trivial_p2 "$worklog"; then
      if [[ -f "$worklog/06-review-qa.md" ]]; then
        open_p0p1="$(awk -F'|' '
          /^##.*Code review findings/ { in_f=1; next }
          /^##[[:space:]]/ && in_f { in_f=0 }
          in_f && tolower($0) ~ /^\|[[:space:]]*(id|#)[[:space:]]*\|/ {
            for (i=1; i<=NF; i++) {
              h=$i; gsub(/^[[:space:]]+|[[:space:]]+$/, "", h); hl=tolower(h)
              if (hl ~ /^sev(erity)?$/) sc=i
              if (hl ~ /^(status|state)$/) st=i
            }
            next
          }
          in_f && sc && st && $0 ~ /^\|/ && $0 !~ /^\|([[:space:]:-]+\|)+[[:space:]]*$/ {
            sev=$sc; stat=$st
            gsub(/`/, "", sev); gsub(/^[[:space:]]+|[[:space:]]+$/, "", sev)
            gsub(/`/, "", stat); gsub(/^[[:space:]]+|[[:space:]]+$/, "", stat)
            if ((tolower(sev)=="p0" || tolower(sev)=="p1") && tolower(stat) !~ /^(fixed|skipped|deferred)$/) c++
          }
          END { print c+0 }
        ' "$worklog/06-review-qa.md" 2>/dev/null || echo 0)"
        if [[ "${open_p0p1:-0}" -gt 0 ]]; then
          ask_out "dev-workflow: $ticket still has $open_p0p1 unresolved P0/P1 finding(s) in 06-review-qa.md. Run /dev-workflow:fix $ticket first, or confirm commit anyway."
        fi
      fi
      is_p0p1=0
      if [[ -f "$worklog/02-spec.md" ]] && grep -qE '(☑|\[[xX]\])[[:space:]]*P[01]([^[:alnum:]]|$)' "$worklog/02-spec.md" 2>/dev/null; then
        is_p0p1=1
      elif [[ -f "$worklog/INDEX.md" ]] && grep -qE '(☑|\[[xX]\])[[:space:]]*P[01]([^[:alnum:]]|$)' "$worklog/INDEX.md" 2>/dev/null; then
        is_p0p1=1
      fi
      if [[ "$is_p0p1" -eq 1 ]] && \
         ! grep -qE '(☑|\[[xX]\])[[:space:]]*Refactor' "$worklog/INDEX.md" 2>/dev/null; then
        g3_ok=1
        grep -qE "CONFIRM G3:[[:space:]]*$ticket[[:space:]]+" "$worklog/INDEX.md" 2>/dev/null || g3_ok=0
        [[ -f "$worklog/03b-human-confirm.md" ]] || g3_ok=0
        if grep -qE '(☑|\[[xX]\])[[:space:]]*P0([^[:alnum:]]|$)' "$worklog/02-spec.md" "$worklog/INDEX.md" 2>/dev/null; then
          grep -qE "CONFIRM G3-PM:[[:space:]]*$ticket[[:space:]]+" "$worklog/INDEX.md" 2>/dev/null || g3_ok=0
        fi
        if [[ "$g3_ok" -eq 0 ]]; then
          staged_code="$({ git diff --cached --name-only 2>/dev/null; [[ "$commit_all" == "1" ]] && git diff --name-only 2>/dev/null; } | grep -vE '(^|/)(worklogs/|\.workspaces/|README|CHANGELOG|docs/|.*\.md$)' || true)"
          if [[ -n "$staged_code" ]]; then
            ask_out "dev-workflow: P0/P1 ticket $ticket has staged code before CONFIRM G3 is recorded. Run /dev-workflow:confirm $ticket first, or confirm commit anyway."
          fi
        fi
      fi
    fi
  fi
fi

allow_out
