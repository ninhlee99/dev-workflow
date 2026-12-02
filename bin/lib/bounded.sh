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
  local limit="$1" pid ticks=0
  shift
  "$@" >/dev/null 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [[ "$ticks" -ge $((limit * 10)) ]]; then
      _dw_kill_tree "$pid"
      wait "$pid" 2>/dev/null || true
      return 124
    fi
    sleep 0.1
    ticks=$((ticks + 1))
  done
  wait "$pid"
}
