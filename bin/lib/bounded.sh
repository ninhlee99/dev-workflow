#!/usr/bin/env bash
# Run a command with a wall-clock limit (macOS ships no `timeout`). A hook that is
# killed by its host lets the action through, so hooks give up first and say so.
# Children first: killing only the top shell leaves a pipeline running.
_dw_kill_tree() {
  local c
  for c in $(pgrep -P "$1" 2>/dev/null || true); do _dw_kill_tree "$c"; done
  kill "$1" 2>/dev/null || true
}

# dw_run_bounded <seconds> <cmd...>: command's exit status, or 124 on timeout.
dw_run_bounded() {
  local limit="$1" pid deadline
  shift
  # Wall clock, not a tick count: polls stretch on a loaded machine.
  deadline=$((SECONDS + limit))
  "$@" >/dev/null 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [[ "$limit" -le 0 || "$SECONDS" -gt "$deadline" ]]; then
      _dw_kill_tree "$pid"
      wait "$pid" 2>/dev/null || true
      return 124
    fi
    sleep 0.1
  done
  wait "$pid"
}
