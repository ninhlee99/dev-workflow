#!/usr/bin/env bash
# Stop hook: remind once when leaving an active build session with dirty code
# and an incomplete G6 gate. Supports both Antigravity and Claude Code stop schemas.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"
# shellcheck source=lib/json.sh
source "$SCRIPT_DIR/lib/json.sh"
# shellcheck source=lib/trivial.sh
source "$SCRIPT_DIR/lib/trivial.sh"
# shellcheck source=lib/bounded.sh
source "$SCRIPT_DIR/lib/bounded.sh"
# shellcheck source=lib/session.sh
source "$SCRIPT_DIR/lib/session.sh"

allow_stop() { printf '{}\n'; exit 0; }

payload="$(cat || true)"
[[ -n "$payload" ]] || allow_stop

flat="$(printf '%s' "$payload" | tr '\r\n' '  ')"
if grep -qE '"(continuationActive|stop_hook_active)"[[:space:]]*:[[:space:]]*true' <<<"$flat"; then
  allow_stop
fi

reason="$(_dw_json_first_str "$payload" "terminationReason")"
[[ -z "$reason" || "$reason" == "NO_TOOL_CALL" || "$reason" == "STOP" || "$reason" == "END_TURN" ]] || allow_stop

cwd="$(_dw_json_first_str "$payload" "cwd")"
if [[ -n "$cwd" && -d "$cwd" ]]; then
  cd "$cwd"
fi

# Only the session that used dev-workflow is reminded, and only about its own edits.
session=0; dw_session_state "$payload" || session=$?
[[ "$session" -ne 1 ]] || allow_stop
if [[ "$session" -eq 0 ]]; then
  top="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  [[ -n "$top" ]] || allow_stop
  own_dirty=0
  while IFS= read -r f; do
    dir="$(cd "$(dirname "$f")" 2>/dev/null && pwd -P)" || continue
    [[ "$dir/" == "$top/"* ]] || continue
    grep -qE '/(worklogs|\.workspaces|\.experience)/' <<<"$dir/" && continue
    # git -C the file's own folder so submodule files are seen too.
    [[ -n "$(git -C "$dir" status --porcelain --untracked-files=all -- "$dir/$(basename "$f")" 2>/dev/null)" ]] && { own_dirty=1; break; }
  done < <(dw_session_edits "$payload")
  [[ "$own_dirty" -eq 1 ]] || allow_stop
fi

dirty="$(git status --porcelain --untracked-files=normal 2>/dev/null | grep -vE '^.{2}[[:space:]]+(.*/)?(worklogs|\.workspaces|\.experience|hosts/antigravity)/' || true)"
[[ -n "$dirty" ]] || allow_stop

export DEV_WORKFLOW_PLUGIN="$PLUGIN_DIR"
export DEV_WORKFLOW_TELEMETRY=0
if ! resolve_ticket_worklog_from_cwd; then
  allow_stop
fi
ticket="$DEV_WORKFLOW_TICKET_RESOLVED"
worklog="$DEV_WORKFLOW_WORKLOG_DIR"
[[ -f "$worklog/INDEX.md" ]] || allow_stop

if grep -qE '☑[[:space:]]*P2|\[[xX]\][[:space:]]*P2' "$worklog/INDEX.md" 2>/dev/null && \
   dw_index_is_trivial "$worklog/INDEX.md"; then
  allow_stop
fi

gate_args=("$ticket" --project "$DEV_WORKFLOW_PROJECT_SLUG_RESOLVED" --min G6)
if grep -qE '(☑|\[[xX]\])[[:space:]]*P[01]([^[:alnum:]]|$)' "$worklog/INDEX.md" 2>/dev/null && \
   ! grep -qE '(☑|\[[xX]\])[[:space:]]*Refactor' "$worklog/INDEX.md" 2>/dev/null; then
  gate_args+=(--strict)
fi
if ! dw_run_bounded "${DEV_WORKFLOW_HOOK_GATE_SECONDS:-7}" "$SCRIPT_DIR/check-gates.sh" "${gate_args[@]}"; then
  msg="dev-workflow: Uncommitted code changes detected on $ticket while G6 is not passing (FAIL, or not finished in time). Run tests/static checks and update 05-impl-log.md before finishing."
  # Claude Code keeps the agent working only on decision "block" (stop_hook_active
  # above prevents a loop); Antigravity uses decision "continue".
  if grep -qE '"(hook_event_name|stop_hook_active)"[[:space:]]*:' <<<"$payload"; then
    printf '{"decision":"block","reason":%s}\n' "$(_dw_json_escape "$msg")"
  else
    printf '{"decision":"continue","reason":%s}\n' "$(_dw_json_escape "$msg")"
  fi
  exit 0
fi

allow_stop
