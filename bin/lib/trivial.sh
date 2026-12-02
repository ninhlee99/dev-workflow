#!/usr/bin/env bash
# Shared Trivial-lane detection for check-gates.sh, hook-guard.sh and hook-stop.sh.
# A worklog INDEX.md is Trivial only when it carries the canonical line from
# references/risk.md: `Trivial: <description>, duplicate-scan clean, Risk=P2`
# (bold/list markers allowed). Negated or placeholder values never qualify.
# Callers still check Risk=P2 themselves.

# dw_index_is_trivial <INDEX.md> -> exit 0 when Trivial, 1 otherwise.
dw_index_is_trivial() {
  local file="$1" line val
  [[ -f "$file" ]] || return 1
  while IFS= read -r line; do
    val="$(printf '%s' "$line" | sed -E 's/\*//g; s/^[[:space:]]*[-+]?[[:space:]]*//')"
    [[ "$val" =~ ^[Tt]rivial[[:space:]]*:(.*)$ ]] || continue
    val="$(printf '%s' "${BASH_REMATCH[1]}" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"
    [[ -n "$val" ]] || continue
    if printf '%s' "$val" | grep -qiE '^(no|false|n/?a|0|tbd|todo|pending|candidate|none|☐|\[[[:space:]]?\]|\.\.\.|…|<[^>]*>)([[:space:][:punct:]]|$)'; then
      continue
    fi
    printf '%s' "$val" | grep -qiE 'duplicate-scan[[:space:]]+clean' || continue
    return 0
  done < <(grep -iE '^[[:space:]]*[-+*]*[[:space:]]*\**[Tt]rivial\**[[:space:]]*:' "$file" 2>/dev/null || true)
  return 1
}
