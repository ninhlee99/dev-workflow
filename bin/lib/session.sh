#!/usr/bin/env bash
# Scope hooks to the session that uses dev-workflow, read from its transcript.
# Patterns anchor on unescaped JSON, so text quoted inside tool results never matches.

# transcript_path from a hook payload (grep: payloads can be large).
dw_transcript_path() {
  LC_ALL=C grep -oE '"transcript_path"[[:space:]]*:[[:space:]]*"[^"\\]*"' <<<"$1" | head -1 |
    sed -E 's/^[^:]*:[[:space:]]*"//; s/"$//' || true
}

# 0 = this session invoked a dev-workflow skill that does ticket or code work · 1 = it did not
# (none, or only read-only / knowledge skills) · 2 = unknown (host sends no transcript).
dw_session_state() {
  local tp f
  tp="$(dw_transcript_path "$1")"
  [[ -n "$tp" ]] || return 2
  [[ "$tp" != */subagents/* ]] || tp="${tp%/subagents/*}.jsonl"
  [[ -f "$tp" ]] || return 1
  LC_ALL=C grep -oE '"(content|text)":"<command-(message|name)>/?dev-workflow(:[a-z-]+)?<|"name":"Skill","input":\{"skill":"dev-workflow(:[a-z-]+)?"' "$tp" |
    grep -qvE 'dev-workflow:(status|check|feedback|clean|learning|coaching)[<"]$'
}

# Files this session (and its subagents) changed with an edit tool, one per line.
dw_session_edits() {
  local tp f
  tp="$(dw_transcript_path "$1")"
  [[ "$tp" != */subagents/* ]] || tp="${tp%/subagents/*}.jsonl"
  for f in "$tp" "${tp%.jsonl}"/subagents/*.jsonl; do
    [[ -f "$f" ]] || continue
    LC_ALL=C grep -ohE '"name":"(Edit|Write|MultiEdit|NotebookEdit)","input":\{("replace_all":(true|false),)?"(file_path|notebook_path)":"[^"\\]*"' "$f" |
      sed -E 's/.*_path":"//; s/"$//' || true
  done | sort -u
}
