#!/usr/bin/env bash
# SessionStart hook: auto-activate Harness² agent mode and surface recurring telemetry gaps.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"
# shellcheck source=lib/json.sh
source "$SCRIPT_DIR/lib/json.sh"
# shellcheck source=lib/session.sh
source "$SCRIPT_DIR/lib/session.sh"

payload="$(cat || true)"
cwd=""
if [[ -n "$payload" ]]; then
  cwd="$(_dw_json_first_str "$payload" "cwd")"
fi
if [[ -n "$cwd" && -d "$cwd" ]]; then
  cd "$cwd"
fi

# Only activate inside a repo that belongs to a dev-workflow project: declared in a
# PROJECT.md Repos table, carrying a .dev-workflow.json marker, or sitting inside a
# workspaces root. Elsewhere stay silent (DEV_WORKFLOW_HARNESS_ALWAYS=1 opts back in).
_dw_session_in_workflow() {
  [[ "${DEV_WORKFLOW_HARNESS_ALWAYS:-0}" == "1" ]] && return 0
  local top real_pwd root real_root
  top="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  [[ -n "$top" && -f "$top/.dev-workflow.json" ]] && return 0
  [[ -f "$PWD/.dev-workflow.json" ]] && return 0
  real_pwd="$(pwd -P)"
  # Inside an explicit workspaces root (not the cwd/ancestor candidates the
  # resolver also probes, which would match every directory).
  for root in "${DEV_WORKFLOW_WORKSPACES_ROOT:-}" "$HOME/.workspaces"; do
    [[ -n "$root" && -d "$root" ]] || continue
    real_root="$(cd "$root" && pwd -P)"
    [[ "$real_pwd" == "$real_root" || "$real_pwd" == "$real_root"/* ]] && return 0
  done
  while IFS= read -r root; do
    [[ -n "$root" && -d "$root" ]] || continue
    [[ -n "$(_dw_match_project_by_cwd_repo "$root" "$PWD" 2>/dev/null || true)" ]] && return 0
  done < <(_dw_collect_workspace_roots 2>/dev/null || true)
  return 1
}
if ! _dw_session_in_workflow; then
  printf '{}\n'
  exit 0
fi

# A new session has not used dev-workflow yet: stay silent (resumed ones are re-announced).
session=0; dw_session_state "$payload" || session=$?
if [[ "$session" -eq 1 ]]; then
  printf '{}\n'
  exit 0
fi

nudge=""
if [[ -x "$PLUGIN_DIR/bin/experience-log.sh" ]]; then
  found_exp=""
  while IFS= read -r root; do
    [[ -n "$root" && -s "$root/.experience/events.jsonl" ]] && { found_exp="$root/.experience"; break; }
  done < <(_dw_collect_workspace_roots 2>/dev/null || true)
  if [[ -n "$found_exp" ]]; then
    summary="$(DEV_WORKFLOW_EXPERIENCE_DIR="$found_exp" "$PLUGIN_DIR/bin/experience-log.sh" summary --min-tickets 2 --json 2>/dev/null || true)"
  else
    summary="$("$PLUGIN_DIR/bin/experience-log.sh" summary --min-tickets 2 --json 2>/dev/null || true)"
  fi
  if grep -qF '"patterns":[{' <<<"$summary"; then
    nudge=" Recurring Harness² telemetry patterns detected — consider running /dev-workflow:evolve."
  fi
fi

msg="dev-workflow Harness² agent is active: use /dev-workflow for ticket work; never invent PASS or confirm phrases.${nudge}"
if [[ -n "${CLAUDE_PLUGIN_ROOT:-}${CLAUDE_CODE:-}${CLAUDE_PROJECT_DIR:-}" ]] || grep -q '"hook_event_name"' <<<"${payload:-}"; then
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' "$(_dw_json_escape "$msg")"
else
  printf '{"injectSteps":[{"systemMessage":%s}]}\n' "$(_dw_json_escape "$msg")"
fi
