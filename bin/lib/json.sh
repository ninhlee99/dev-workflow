#!/usr/bin/env bash
# Shared pure-POSIX/awk JSON helpers for dev-workflow (zero Python dependency).

_dw_json_escape() {
  local escaped
  escaped="$(printf '%s' "$1" | LC_ALL=C awk '
    BEGIN {
      ORS = ""
      for (i = 1; i < 32; i++) {
        ch = sprintf("%c", i)
        if (i == 8) esc[ch] = "\\b"
        else if (i == 9) esc[ch] = "\\t"
        else if (i == 10) esc[ch] = "\\n"
        else if (i == 12) esc[ch] = "\\f"
        else if (i == 13) esc[ch] = "\\r"
        else esc[ch] = sprintf("\\u%04x", i)
      }
      first = 1
    }
    {
      if (!first) printf "\\n"
      first = 0
      n = length($0)
      for (k = 1; k <= n; k++) {
        c = substr($0, k, 1)
        if (c == "\\") printf "\\\\"
        else if (c == "\"") printf "\\\""
        else if (c in esc) printf "%s", esc[c]
        else printf "%s", c
      }
    }
    END {
      # Preserve explicit trailing newline in printf "%s" only if last char was \n; printf "%s" preserves it cleanly, awk sees empty trailing record only if ended cleanly
    }
  ')"
  if [[ "$1" == *$'\n' ]]; then
    escaped="${escaped}\\n"
  fi
  printf '"%s"' "$escaped"
}

_dw_json_array() {
  if [[ $# -eq 0 ]]; then
    printf '[]'
    return
  fi
  local first=1 item
  printf '['
  for item in "$@"; do
    [[ -z "$item" ]] && continue
    if [[ $first -eq 1 ]]; then
      first=0
    else
      printf ', '
    fi
    _dw_json_escape "$item"
  done
  printf ']'
}

# Extract first top-level/object JSON string value for a given key outside string literals.
_dw_json_first_str() {
  local raw="$1" key="$2"
  printf '%s' "$raw" | LC_ALL=C awk -v target="$key" '
    function uni(hex,    k, d, v) {
      v = 0
      for (k = 1; k <= 4; k++) {
        d = index("0123456789abcdef", tolower(substr(hex, k, 1)))
        if (!d) return "u" hex
        v = v * 16 + d - 1
      }
      # ASCII is all that shell parsing needs (Go encoders escape < > & this way).
      return (v > 0 && v < 128) ? sprintf("%c", v) : "\\u" hex
    }
    BEGIN { ORS = "" }
    {
      s = s (NR > 1 ? " " : "") $0
    }
    END {
      n = length(s)
      i = 1
      while (i <= n) {
        c = substr(s, i, 1)
        if (c == "\"") {
          # Parse JSON string literal
          i++
          str = ""
          while (i <= n) {
            ch = substr(s, i, 1)
            if (ch == "\\") {
              nxt = (i < n ? substr(s, i + 1, 1) : "")
              if (nxt == "u") { str = str uni(substr(s, i + 2, 4)); i += 6; continue }
              if (nxt == "n") str = str "\n"
              else if (nxt == "r") str = str "\r"
              else if (nxt == "t") str = str "\t"
              else str = str nxt
              i += 2
              continue
            }
            if (ch == "\"") { i++; break }
            str = str ch
            i++
          }
          # Look ahead past whitespace for ":" (meaning this string was an object key)
          j = i
          while (j <= n && substr(s, j, 1) ~ /[ \t\r\n]/) j++
          if (substr(s, j, 1) == ":" && str == target) {
            j++
            while (j <= n && substr(s, j, 1) ~ /[ \t\r\n]/) j++
            if (substr(s, j, 1) == "\"") {
              j++
              val = ""
              while (j <= n) {
                ch = substr(s, j, 1)
                if (ch == "\\") {
                  nxt = (j < n ? substr(s, j + 1, 1) : "")
                  if (nxt == "u") { val = val uni(substr(s, j + 2, 4)); j += 6; continue }
                  if (nxt == "n") val = val "\n"
                  else if (nxt == "r") val = val "\r"
                  else if (nxt == "t") val = val "\t"
                  else val = val nxt
                  j += 2
                  continue
                }
                if (ch == "\"") break
                val = val ch
                j++
              }
              print val
              exit
            }
          }
          continue
        }
        i++
      }
    }
  '
}
