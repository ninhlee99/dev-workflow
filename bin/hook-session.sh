#!/usr/bin/env bash
# SessionStart hook: auto-activate Harness² agent mode and surface recurring telemetry gaps.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"
# shellcheck source=lib/json.sh
source "$SCRIPT_DIR/lib/json.sh"

payload="$(cat || true)"
cwd=""
if [[ -n "$payload" ]]; then
  cwd="$(_dw_json_first_str "$payload" "cwd")"
fi
if [[ -n "$cwd" && -d "$cwd" ]]; then
  cd "$cwd"
fi

nudge=""
if [[ -x "$PLUGIN_DIR/bin/experience-log.sh" ]]; then
  found_exp=""
  while IFS= read -r root; do
    [[ -n "$root" && -s "$root/.experience/events.jsonl" ]] && { found_exp="$root/.experience"; break; }
  done < <(_dw_collect_workspace_roots 2>/dev/null || true)
  if [[ -n "$found_exp" ]]; then
    summary="$(DEV_WORKFLOW_EXPERIENCE_DIR="$found_exp" "$PLUGIN_DIR/bin/experience-log.sh" summary --min-tickets 2 2>/dev/null || true)"
  else
    summary="$("$PLUGIN_DIR/bin/experience-log.sh" summary --min-tickets 2 2>/dev/null || true)"
  fi
  if printf '%s' "$summary" | grep -qE '^[0-9]+[[:space:]]+[0-9]+[[:space:]]+[0-9]+[[:space:]]+[a-zA-Z0-9_-]' && \
     ! printf '%s' "$summary" | grep -q 'no pattern meets'; then
    nudge=" Recurring Harness² telemetry patterns detected — consider running /dev-workflow:evolve."
  fi
fi

msg="dev-workflow Harness² agent is active (Level-1 Propose->Probe->Compose, 5-pillar anti-drift guardrails, parallel wave mini-tasks + independent peer review via bin/mini-task.sh, DEV_WORKFLOW_TELEMETRY=1). Manual /dev-workflow:<stage> skills remain on-demand.${nudge}"
if [[ -n "${CLAUDE_PLUGIN_ROOT:-}${CLAUDE_CODE:-}${CLAUDE_PROJECT_DIR:-}" ]] || printf '%s' "${payload:-}" | grep -q '"hook_event_name"'; then
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' "$(_dw_json_escape "$msg")"
else
  printf '{"injectSteps":[{"systemMessage":{"systemMessage":%s}}]}\n' "$(_dw_json_escape "$msg")"
fi
