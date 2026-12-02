#!/usr/bin/env bash
# worklog-init.sh — Bootstrap isolated worklog skeleton from templates/ in one call (zero token waste).
# Usage:
#   worklog-init.sh <Ticket_ID> [--project <slug>] [--type <Bug|New feature|Spec change|Requirement change|Refactor>] [--risk <P0|P1|P2>] [--ui <yes|no>]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"

TICKET=""
PROJECT_SLUG="${DEV_WORKFLOW_PROJECT_SLUG:-}"
TICKET_TYPE=""
RISK=""
TOUCHES_UI=""

usage() {
  cat <<EOF
Usage: $(basename "$0") <Ticket_ID> [--project <slug>] [--type <type>] [--risk <P0|P1|P2>] [--ui <yes|no>]
EOF
  exit 2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) [[ $# -ge 2 ]] || usage; PROJECT_SLUG="$2"; shift 2 ;;
    --type) [[ $# -ge 2 ]] || usage; TICKET_TYPE="$2"; shift 2 ;;
    --risk) [[ $# -ge 2 ]] || usage; RISK="$(printf '%s' "$2" | tr '[:lower:]' '[:upper:]')"; shift 2 ;;
    --ui) [[ $# -ge 2 ]] || usage; TOUCHES_UI="$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')"; shift 2 ;;
    -h|--help) usage ;;
    -*) echo "Unknown flag: $1" >&2; usage ;;
    *)
      if [[ -z "$TICKET" ]]; then TICKET="$1"; shift
      else echo "Unexpected arg: $1" >&2; usage
      fi
      ;;
  esac
done

[[ -n "$TICKET" ]] || usage

if [[ -n "$TICKET_TYPE" ]]; then
  case "$(printf '%s' "$TICKET_TYPE" | tr '[:upper:]' '[:lower:]' | tr '_-' '  ')" in
    bug) TICKET_TYPE="Bug" ;;
    "new feature"|feature) TICKET_TYPE="New feature" ;;
    "spec change") TICKET_TYPE="Spec change" ;;
    "requirement change") TICKET_TYPE="Requirement change" ;;
    refactor) TICKET_TYPE="Refactor" ;;
    *) echo "ERROR: --type must be Bug|New feature|Spec change|Requirement change|Refactor (got '$TICKET_TYPE')" >&2; exit 2 ;;
  esac
fi
if [[ -n "$RISK" && ! "$RISK" =~ ^P[012]$ ]]; then
  echo "ERROR: --risk must be P0|P1|P2 (got '$RISK')" >&2; exit 2
fi
if [[ -n "$TOUCHES_UI" && "$TOUCHES_UI" != "yes" && "$TOUCHES_UI" != "no" ]]; then
  echo "ERROR: --ui must be yes|no (got '$TOUCHES_UI')" >&2; exit 2
fi
if [[ "$TICKET" == .* || "$TICKET" == */* || "$TICKET" == *..* ]]; then
  echo "ERROR: invalid Ticket_ID '$TICKET'" >&2
  exit 2
fi

resolve_project_home "$PROJECT_SLUG" || {
  echo "ERROR: cannot resolve project home (run :learning or pass --project <slug>)" >&2
  exit 2
}

HOME_P="$DEV_WORKFLOW_PROJECT_HOME"
SLUG="$DEV_WORKFLOW_PROJECT_SLUG_RESOLVED"
WDIR="$HOME_P/worklogs/$TICKET"
mkdir -p "$WDIR"
ACTIVE_BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
{
  printf '%s\n' "$TICKET"
  # Hooks fall back to this ticket only on the same branch (see resolve-paths.sh).
  if [[ -n "$ACTIVE_BRANCH" && "$ACTIVE_BRANCH" != "HEAD" ]]; then printf 'branch: %s\n' "$ACTIVE_BRANCH"; fi
} >"$HOME_P/worklogs/.active-ticket"

TODAY="$(date +%Y-%m-%d)"
created=0

_copy_tpl() {
  local tpl_name="$1"
  local dest="$WDIR/$tpl_name"
  local src="$PLUGIN_DIR/templates/$tpl_name"
  [[ -f "$dest" || ! -f "$src" ]] && return 0
  DW_TICKET="$TICKET" DW_TODAY="$TODAY" DW_TYPE="$TICKET_TYPE" DW_RISK="$RISK" DW_UI="$TOUCHES_UI" awk '
    {
      line = $0
      gsub(/\[Ticket_ID\]|\[ID\]/, ENVIRON["DW_TICKET"], line)
      gsub(/\[YYYY-MM-DD\]/, ENVIRON["DW_TODAY"], line)
      if (ENVIRON["DW_TYPE"] != "" && line ~ /Type:/) {
        t = ENVIRON["DW_TYPE"]
        gsub("☐ " t, "☑ " t, line)
      }
      if (ENVIRON["DW_RISK"] != "" && line ~ /Risk:/) {
        r = ENVIRON["DW_RISK"]
        gsub("☐ " r, "☑ " r, line)
      }
      if (ENVIRON["DW_UI"] == "yes" && line ~ /Touches UI\?/) {
        gsub("☐ Yes", "☑ Yes", line)
      } else if (ENVIRON["DW_UI"] == "no" && line ~ /Touches UI\?/) {
        gsub("☐ No", "☑ No", line)
      }
      print line
    }
  ' "$src" >"$dest"
  created=$((created + 1))
}

_copy_tpl "INDEX.md"
_copy_tpl "01-intent.md"
_copy_tpl "02-spec.md"
if [[ "$RISK" == "P0" ]]; then
  _copy_tpl "02b-security.md"
fi
if [[ "$TICKET_TYPE" != "Refactor" || "$RISK" == "P0" ]]; then
  _copy_tpl "03-clarify-report.md"
  _copy_tpl "03-qa-log.md"
  _copy_tpl "03b-human-confirm.md"
  _copy_tpl "04-plan.md"
fi
_copy_tpl "05-impl-log.md"
_copy_tpl "06-review-qa.md"
_copy_tpl "06b-test-evidence.md"
_copy_tpl "07-ship.md"
if [[ "$RISK" != "P2" ]]; then
  _copy_tpl "08-semantic-audit.md"
fi

printf 'initialized: project=%s worklog=%s files_created=%d active_ticket=%s\n' \
  "$SLUG" "$WDIR" "$created" "$TICKET"
