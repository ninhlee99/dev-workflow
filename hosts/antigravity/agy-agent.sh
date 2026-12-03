#!/usr/bin/env bash
# Print one Claude-format agents/<name>.md in Antigravity format (agy tool names + subagent flags).
# Used by rebuild.sh and by bin/evolve-eval.sh bundle parity.
set -euo pipefail
case "$(basename "$1")" in
  reviewer.md) tools="read_file, run_command, send_message" ;;
  builder.md)  tools="read_file, edit_file, write_file, run_command, send_message" ;;
  harness2.md) tools="read_file, edit_file, write_file, run_command, manage_task, invoke_subagent, send_message" ;;
  *) echo "FAIL: no agy tool mapping for $1 (add it to $0)" >&2; exit 1 ;;
esac
awk -v tools="$tools" '
  /^tools:/ && !done { print "subagent: true"; print "mainAgent: false"; print "tools: [" tools "]"; done = 1; next }
  { print }
' "$1"
