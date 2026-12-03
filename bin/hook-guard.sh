#!/usr/bin/env bash
# PreToolUse hook for run_command: fail-open fast guard on git commit/push
# when inside an active dev-workflow repo with failing gates or OPEN P0/P1.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/resolve-paths.sh
source "$SCRIPT_DIR/lib/resolve-paths.sh"
# shellcheck source=lib/json.sh
source "$SCRIPT_DIR/lib/json.sh"
# shellcheck source=lib/trivial.sh
source "$SCRIPT_DIR/lib/trivial.sh"
# shellcheck source=lib/secrets.sh
source "$SCRIPT_DIR/lib/secrets.sh"
# shellcheck source=lib/bounded.sh
source "$SCRIPT_DIR/lib/bounded.sh"
# shellcheck source=lib/session.sh
source "$SCRIPT_DIR/lib/session.sh"

payload="$(cat || true)"

# Claude Code sends hook_event_name/tool_input; Antigravity sends toolCall.
# Claude Code: pass-through is `{}` (never permissionDecision "allow": the Bash
# matcher would then auto-approve every shell command past the user's rules), and
# a prompt is hookSpecificOutput.permissionDecision "ask". Top-level
# {"decision":"ask"} is ignored there.
DW_HOOK_HOST="agy"
# Large inputs go to grep -q by here-string / process substitution: in a pipe, grep
# exiting early kills the writer and pipefail turns a match into "no match".
if grep -qE '"(hook_event_name|tool_input)"[[:space:]]*:' <<<"$payload"; then
  DW_HOOK_HOST="claude"
fi
allow_out() {
  if [[ "$DW_HOOK_HOST" == "claude" ]]; then printf '{}\n'; else printf '{"decision":"allow"}\n'; fi
  exit 0
}
ask_out() {
  if [[ "$DW_HOOK_HOST" == "claude" ]]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":%s}}\n' "$(_dw_json_escape "$1")"
  else
    printf '{"decision":"ask","reason":%s}\n' "$(_dw_json_escape "$1")"
  fi
  exit 0
}

[[ -n "$payload" ]] || allow_out
# Fast path: the JSON/shell parsers below are quadratic, and without "git" there is
# nothing to guard.
# Quotes/backslashes are dropped first so g''it or g\it do not slip past.
LC_ALL=C grep -qi git < <(LC_ALL=C tr -d "\"'\\\\" <<<"$payload") || allow_out
# Guard only sessions that used dev-workflow (hosts without a transcript keep the guard).
session=0; dw_session_state "$payload" || session=$?
[[ "$session" -ne 1 ]] || allow_out

# Oversized payloads would outlast the hook timeout in the awk parsers (and a timeout
# lets the command through), so they get a linear, deliberately coarse scan instead.
DW_BIG=0
if [[ "${#payload}" -gt 100000 ]]; then
  DW_BIG=1
  cmd=""
  cwd="$(LC_ALL=C sed -nE 's/.*"cwd"[[:space:]]*:[[:space:]]*"([^"\\]*)".*/\1/p' <<<"$payload")"
else
  cmd="$(_dw_json_first_str "$payload" "CommandLine")"
  if [[ -z "$cmd" ]]; then
    cmd="$(_dw_json_first_str "$payload" "command")"
  fi
  cwd="$(_dw_json_first_str "$payload" "cwd")"
fi

# Quote-aware parser: inspects all unquoted shell segments, skips env/wrapper prefixes,
# handles /usr/bin/git + git -C <dir>, and prioritizes push (G8) over commit (G7).
_extract_git_info() {
  printf '%s' "$1" | LC_ALL=C awk '
    # Split a shell string on unquoted ; newline && || | and append to segs[].
    function split_segs(s,    n, i, c, nxt, in_sq, in_dq, seg, word, e, from, depth_p, ch, qc) {
      n = length(s); in_sq = 0; in_dq = 0; seg = ""
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        nxt = (i < n ? substr(s, i+1, 1) : "")
        if (c == "$" && nxt == "\047" && !in_sq && !in_dq) {
          word = ""
          for (i += 2; i <= n && substr(s, i, 1) != "\047"; i++) {
            if (substr(s, i, 1) == "\\") { i++; continue }
            word = word substr(s, i, 1)
          }
          seg = seg "\047" word "\047"
          continue
        }
        # "$(cmd)" and `cmd` run even inside double quotes: queue them as subshells.
        if (!in_sq && ((in_dq && c == "$" && nxt == "(") || c == "`")) {
          if (c == "`") { for (e = i + 1; e <= n && substr(s, e, 1) != "`"; e++); from = i + 1 }
          else {
            depth_p = 1; qc = ""
            for (e = i + 2; e <= n; e++) {
              ch = substr(s, e, 1)
              # Parens inside quotes do not count.
              if (ch == "\\" && qc != "\047") { e++; continue }
              if (qc != "") { if (ch == qc) qc = ""; continue }
              if (ch == "\047" || ch == "\"") { qc = ch; continue }
              if (ch == "(") depth_p++
              if (ch == ")" && --depth_p == 0) break
            }
            from = i + 2
          }
          if (e <= n) {
            segs[++sc] = "("; split_segs(substr(s, from, e - from)); segs[++sc] = ")"
            seg = seg "$x"; i = e; continue
          }
        }
        if (!in_sq && c == "\\") { if (nxt != "\n") seg = seg c nxt; i++; continue }
        # Unquoted comment: skip to end of line so its quotes do not open a string.
        if (c == "#" && !in_sq && !in_dq && (i == 1 || substr(s, i-1, 1) ~ /[ \t\n;&|]/)) {
          while (i < n && substr(s, i+1, 1) != "\n") i++
          continue
        }
        if (c == "\047" && !in_dq) { in_sq = !in_sq; seg = seg c; continue }
        if (c == "\"" && !in_sq) { in_dq = !in_dq; seg = seg c; continue }
        if (!in_sq && !in_dq) {
          if (substr(s, i, 3) == "<<<") { seg = seg " <<< "; i += 2; continue }
          if (c == ";" || c == "\n") { sc++; segs[sc] = seg; seg = ""; continue }
          if ((c == "&" && nxt == "&") || (c == "|" && nxt == "|")) {
            sc++; segs[sc] = seg; seg = ""; i++; continue
          }
          if (c == "|") { sc++; segs[sc] = seg; seg = ""; piped[sc] = 1; continue }
          # Background "&" separates commands; ">&" and "&>" are redirections.
          if (c == "&" && nxt != ">" && seg !~ /[<>]$/) { sc++; segs[sc] = seg; seg = ""; continue }
        }
        seg = seg c
      }
      if (seg != "") { sc++; segs[sc] = seg }
    }
    # Queue a nested command line: it starts in the current cd and cannot leak its own.
    function child_shell(code) {
      segs[++sc] = "("
      segs[++sc] = "cd-reset \"" wd "\""
      split_segs(code)
      segs[++sc] = ")"
    }
    # Record a path the commit will take from the worktree: kind T (tracked edits) or
    # U (also untracked files), F (also ignored ones: add -f), the directory it is relative to, and the pathspec.
    # Text the shell would expand cannot be known here, so it widens to the repo.
    function spec(kind, dir, path,    rec) {
      sub(/\)+$/, "", path)
      if (path == "") return
      if (path ~ /[$`]/) path = ":/"
      rec = kind sprintf("%c", 31) dir sprintf("%c", 31) path sprintf("%c", 29)
      if (!index(sprintf("%c", 29) specs, sprintf("%c", 29) rec)) specs = specs rec
    }
    # Redirection token: returns how many tokens it spans (0 when not one).
    function redir(t) {
      if (t !~ /^([0-9]*|&)[<>]/) return 0
      return t ~ /^([0-9]*|&)[<>&|]+$/ ? 2 : 1
    }
    function git_dir(cdir) {
      if (cdir == "") return wd
      return (wd != "" && cdir !~ /^[\/~]/) ? wd "/" cdir : cdir
    }
    BEGIN { specs = ""; commit_specs = ""; has_commit = 0; commit_c = ""; commit_all = 0; has_push = 0; push_c = "" }
    { line[NR] = $0 }
    END {
      # Whole command at once (quotes span lines). Heredoc bodies are data, not
      # commands, unless they feed a shell.
      sc = 0; all = ""
      for (i = 1; i <= NR; i++) {
        l = line[i]
        all = all (all != "" ? "\n" : "") l
        if (!match(l, /(^|[^<])<<-?[[:space:]]*["\047]?[A-Za-z_][A-Za-z0-9_]*/)) continue
        word = substr(l, RSTART, RLENGTH)
        dash = (word ~ /<<-/)
        sub(/^.*<<-?[[:space:]]*["\047]?/, "", word)
        end = 0
        for (j = i + 1; j <= NR; j++) {
          t = line[j]; if (dash) sub(/^\t+/, "", t)
          if (t == word) { end = j; break }
        }
        if (!end) continue
        if (l ~ /(^|[;&|\/[:space:]])(ba|z)?sh([[:space:]][^|;&]*)?<</ ||
            l ~ /\|[[:space:]]*([^[:space:]|;&]*\/)?(ba|z)?sh([[:space:];&]|$)/ ||
            l ~ /(^|[;&|[:space:]])(source|\.)[[:space:]]+\/dev\/stdin/) {
          # A shell body is parsed on its own so its quotes cannot leak past the terminator.
          split_segs(all); all = ""
          body = ""
          for (j = i + 1; j < end; j++) body = body line[j] "\n"
          segs[++sc] = "("; split_segs(body); segs[++sc] = ")"
        }
        i = end
      }
      split_segs(all)

      wd = ""; depth = 0; closes = 0
      for (idx = 1; idx <= sc; idx++) {
        while (closes > 0 && depth > 0) { wd = stack[depth--]; closes-- }
        if (env_cd) { wd = env_saved; env_cd = 0 }
        seg = segs[idx]
        # Unquoted parens open/close subshells: cd inside one stays inside it.
        bare = seg
        gsub(/\\./, "", bare); gsub(/"[^"]*"|\047[^\047]*\047/, "", bare)
        for (o = gsub(/\(/, "", bare); o > 0; o--) stack[++depth] = wd
        closes = gsub(/\)/, "", bare)
        # Tokenize segment preserving quotes for clean stripping
        tc = 0; tok_in_sq = 0; tok_in_dq = 0; cur = ""; has_tok = 0
        m = length(seg)
        for (i = 1; i <= m; i++) {
          c = substr(seg, i, 1)
          nxt = (i < m ? substr(seg, i+1, 1) : "")
          if (!tok_in_sq && c == "\\") { cur = cur nxt; has_tok = 1; i++; continue }
          if (c == "\047" && !tok_in_dq) { tok_in_sq = !tok_in_sq; has_tok = 1; continue }
          if (c == "\"" && !tok_in_sq) { tok_in_dq = !tok_in_dq; has_tok = 1; continue }
          if (!tok_in_sq && !tok_in_dq && (c == " " || c == "\t")) {
            if (has_tok) { tc++; tok[tc] = cur; cur = ""; has_tok = 0 }
          } else {
            cur = cur c; has_tok = 1
          }
        }
        if (has_tok) { tc++; tok[tc] = cur }

        j = 1; from_stdin = 0
        while (j <= tc) {
          # Subshell / command-substitution openers: "(git", "x=$(git".
          sub(/^([A-Za-z_][A-Za-z0-9_]*=)?\$?\(+/, "", tok[j])
          t = tok[j]
          # Redirections before the command: ">log git", "2> f git".
          if (t ~ /^([0-9]*|&)[<>]/) { j += (t ~ /^([0-9]*|&)[<>&|]+$/ ? 2 : 1); continue }
          # "case x in pat) cmd": skip through the pattern.
          if (t == "case") { while (j <= tc && tok[j] !~ /\)$/) j++; j++; continue }
          # A later case arm: "pat) cmd".
          if (t ~ /^[^()]*\)$/) { j++; continue }
          # Wrappers that take their own flags before the real command.
          if (t == "env" || t == "xargs" || t == "exec" || t == "sudo") {
            j++
            if (t == "xargs") from_stdin = 1
            # Which flags take a value depends on the wrapper.
            takes = (t == "env" ? "^-[uCS]$" : t == "sudo" ? "^-[ugChp]$" : t == "exec" ? "^-a$" : "^-[nPILsdE]$")
            while (j <= tc && tok[j] ~ /^-/) {
              if (t == "env" && tok[j] == "-C" && j < tc) { env_saved = wd; env_cd = 1; wd = (tok[j+1] ~ /^[\/~]/ || wd == "") ? tok[j+1] : wd "/" tok[j+1] }
              j += (tok[j] ~ takes ? 2 : 1)
            }
            continue
          }
          if (t == "" || t == "{" || t == "!" || t == "if" || t == "then" || t == "else" || t == "elif" || t == "while" || t == "until" || t == "do") { j++; continue }
          if (t ~ /^[A-Za-z_][A-Za-z0-9_]*=.*/ || t == "command" || t == "rtk" || t == "bypass" || t == "nohup" || t == "time" || t == "nice") {
            j++; continue
          }
          if (t == "timeout" && j + 1 <= tc && tok[j+1] ~ /^[0-9]+([smhd]?)$/) {
            j += 2; continue
          }
          break
        }
        if (j > tc) continue
        # Remember text printed into a pipe, in case a shell reads it.
        feed = fed; fed = ""
        if (piped[idx] && (tok[j] == "echo" || tok[j] == "printf")) {
          for (k = j + 1; k <= tc; k++) if (tok[k] !~ /^-[neE]+$/) fed = fed (fed == "" ? "" : " ") tok[k]
          gsub(/\\n/, "\n", fed)
        }
        cmd_bin = tok[j]
        sub(/^.*\//, "", cmd_bin)
        # macOS filesystems are case-insensitive: "GIT" runs git.
        if (tolower(cmd_bin) == "git") cmd_bin = "git"
        if (cmd_bin == "cd-reset" && j < tc) { wd = tok[j+1]; continue }
        if (cmd_bin == "cd" && j < tc) {
          d = tok[j+1]; sub(/\)+$/, "", d)
          if (d == "-") wd = ""
          else if (d ~ /^[\/~]/ || wd == "") wd = d
          else wd = wd "/" d
          continue
        }
        if (cmd_bin == "sh" || cmd_bin == "bash" || cmd_bin == "zsh") {
          # Options end at the first operand (a script name); -o/-O take a value.
          for (k = j + 1; k <= tc; k++) {
            if (tok[k] == "<<<" && k < tc) { child_shell(tok[k+1]); feed = ""; break }
            if (tok[k] ~ /^<<<./) { child_shell(substr(tok[k], 4)); feed = ""; break }
            if (tok[k] ~ /^-[A-Za-z]*c$/ && k < tc) { child_shell(tok[k+1]); feed = ""; break }
            if (tok[k] ~ /^[-+][A-Za-z]*[oO]$/ || tok[k] ~ /^--(rcfile|init-file)$/) { k++; continue }
            if (tok[k] !~ /^[-+]/) { feed = ""; break }
          }
          # No script and no -c: the shell reads what was piped in.
          if (feed != "") child_shell(feed)
          continue
        }
        if (cmd_bin == "eval" && j < tc) {
          rest = tok[j+1]
          for (k = j + 2; k <= tc; k++) rest = rest " " tok[k]
          child_shell(rest)
          continue
        }
        if (cmd_bin != "git") continue

        cdir = ""
        k = j + 1
        while (k <= tc) {
          t = tok[k]
          if (t == "-C" && k + 1 <= tc) { cdir = tok[k+1]; k += 2; continue }
          if (t ~ /^-C.+/) { cdir = substr(t, 3); k++; continue }
          if (t == "-c" || t == "--git-dir" || t == "--work-tree" || t == "--namespace" || t == "--exec-path") {
            k += 2; continue
          }
          if (t ~ /^-/) { k++; continue }
          sub(/\)+$/, "", t)
          if (t == "push" || t == "commit") cdir = git_dir(cdir)
          # "git add x && git commit": the hook runs before the add, so remember its paths.
          if (t == "add" || t == "stage") {
            kind = "U"; npath = 0; dry = 0; wide = 0; opts = 1; force = 0; listed = from_stdin
            for (q = k + 1; q <= tc; q++) {
              a = tok[q]
              if (redir(a)) { q += redir(a) - 1; continue }
              if (opts && a == "--") { opts = 0; continue }
              if (opts && a ~ /^-/) {
                if (a == "--dry-run" || a ~ /^-[A-Za-z]*n/) dry = 1
                if (a == "--force" || a ~ /^-[A-Za-z]*f/) force = 1
                if (a == "--pathspec-from-file") { listed = 1; q++; continue }
                if (a ~ /^--pathspec-from-file=/) listed = 1
                if (a == "--update" || a == "--patch" || a ~ /^-[A-Za-z]*[up]/) kind = "T"
                if (a == "--all" || a == "--update" || a ~ /^-[A-Za-z]*[Au]/) wide = 1
                continue
              }
              path_of[++npath] = a
            }
            if (force && kind == "U") kind = "F"
            if (!dry) {
              # Paths read from a file or stdin are unknown here: take the whole repo.
              if (listed) spec(kind, git_dir(cdir), ":/")
              for (q = 1; q <= npath; q++) spec(kind, git_dir(cdir), path_of[q])
              if (!npath && wide) spec(kind, git_dir(cdir), ":/")
            }
          }
          if (t == "push") { has_push = 1; push_c = cdir; break }
          if (t == "commit") {
            has_commit = 1; commit_c = cdir
            # -a/--all only counts as a flag of this commit segment; option values
            # (-m "fix all", -F file, --author x) are skipped, `--` ends options.
            for (q = k + 1; q <= tc; q++) {
              a = tok[q]
              if (a == "--") { for (q++; q <= tc; q++) spec("T", cdir, tok[q]); break }
              if (redir(a)) { q += redir(a) - 1; continue }
              if (a == "--pathspec-from-file") { spec("T", cdir, ":/"); q++; continue }
              if (a ~ /^--pathspec-from-file=/) { spec("T", cdir, ":/"); continue }
              if (a == "--cleanup" || a == "--trailer") { q++; continue }
              if (a == "-m" || a == "-F" || a == "-C" || a == "-c" || a == "-t" || a == "--message" || a == "--file" || a == "--author" || a == "--date" || a == "--template" || a == "--fixup" || a == "--squash" || a == "--reuse-message" || a == "--reedit-message") { q++; continue }
              if (a == "--all") { commit_all = 1; continue }
              if (a ~ /^-[A-Za-z]+$/) {
                # Short cluster: flags up to the first value-taking letter (-am msg is -a).
                cl = substr(a, 2)
                for (r = 1; r <= length(cl); r++) {
                  ch = substr(cl, r, 1)
                  if (ch == "a") commit_all = 1
                  # A value-taking letter ends the cluster; the value is the next token
                  # unless it is attached.
                  if (ch ~ /[mFCct]/) { if (r == length(cl)) q++; break }
                  if (ch ~ /[Su]/) break
                }
                continue
              }
              if (a !~ /^-/ && a !~ /^\)+$/) spec("T", cdir, a)
            }
            commit_specs = specs
          }
          break
        }
      }
      if (has_commit || has_push) print has_commit "\t" commit_c "\t" commit_all "\t" has_push "\t" push_c "\t" commit_specs
    }
  '
}

if [[ "$DW_BIG" -eq 1 ]]; then
  big_commit=0; big_push=0
  # JSON-escaped quotes (\") are allowed between git and the subcommand.
  LC_ALL=C grep -qE 'git([^;&|"]|\\"){0,200}[[:space:]]commit' <<<"$payload" && big_commit=1
  LC_ALL=C grep -qE 'git([^;&|"]|\\"){0,200}[[:space:]]push' <<<"$payload" && big_push=1
  big_dir="$(LC_ALL=C grep -oE 'git -C (\\"[^"\\]+\\"|[^ ;&|"\\]+)( +-[A-Za-z-]+( +[^ ;&|"\\-][^ ;&|"\\]*=[^ ;&|"\\]*)?)* +(commit|push)' <<<"$payload" || true)"
  big_dir="${big_dir%%$'\n'*}"; big_dir="${big_dir#git -C }"
  # A quoted path may itself contain " -", so cut at its closing quote.
  q='\"'
  if [[ "$big_dir" == "$q"* ]]; then big_dir="${big_dir#"$q"}"; big_dir="${big_dir%%"$q"*}"; else big_dir="${big_dir%% *}"; fi
  if [[ -z "$big_dir" ]]; then
    # No -C: follow a leading "cd <dir>".
    big_dir="$(LC_ALL=C grep -oE '"(command|CommandLine)"[[:space:]]*:[[:space:]]*" *cd +(\\"[^"\\]+\\"|[^ ;&|"\\]+)' <<<"$payload" || true)"
    big_dir="${big_dir%%$'\n'*}"; big_dir="${big_dir#*cd }"; big_dir="${big_dir#"${big_dir%%[! ]*}"}"
    big_dir="${big_dir#"$q"}"; big_dir="${big_dir%"$q"}"
  fi
  big_specs=""
  if LC_ALL=C grep -qE 'git([^;&|"]|\\"){0,200}[[:space:]](add|stage)[[:space:]]' <<<"$payload"; then
    big_kind=U
    LC_ALL=C grep -qE '[[:space:]](add|stage)([[:space:]]+[^;&|"[:space:]]+)*[[:space:]]+(-[A-Za-z]*f[A-Za-z]*|--force)([[:space:]]|$)' <<<"$payload" && big_kind=F
    big_specs="$big_kind"$'\x1f'"$big_dir"$'\x1f'":/"$'\x1d'
  fi
  # "git commit <path>": which paths is unknown here, so take every tracked edit.
  if LC_ALL=C grep -qE 'git([^;&|"]|\\"){0,200}[[:space:]]commit[[:space:]]+(--[[:space:]]+)?[^-;&|"\\<>[:space:]][^;&|"\\<>[:space:]]*($|[;&|"\\[:space:]])' <<<"$payload"; then
    big_specs="${big_specs}T"$'\x1f'"$big_dir"$'\x1f'":/"$'\x1d'
  fi
  info=""
  [[ "$big_commit$big_push" == "00" ]] || info="$big_commit"$'\t'"$big_dir"$'\t0\t'"$big_push"$'\t'"$big_dir"$'\t'"$big_specs"
else
  info="$(_extract_git_info "$cmd" || true)"
fi
[[ -n "$info" ]] || allow_out
# Fields are tab-separated and cdir fields may be empty: split by hand, since
# `read` with IFS=$'\t' would collapse empty fields.
has_commit="${info%%$'\t'*}"; rest="${info#*$'\t'}"
commit_c="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"
commit_all="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"
has_push="${rest%%$'\t'*}"
rest="${rest#*$'\t'}"
push_c="${rest%%$'\t'*}"
commit_specs="${rest#*$'\t'}"
[[ "$has_commit" == "1" ]] || has_commit=0
[[ "$commit_all" == "1" ]] || commit_all=0
[[ "$has_push" == "1" ]] || has_push=0
commit_c="$(_dw_expand_tilde "$commit_c")"
push_c="$(_dw_expand_tilde "$push_c")"
[[ "$has_commit" -eq 1 || "$has_push" -eq 1 ]] || allow_out

if [[ -n "$cwd" && -d "$cwd" ]]; then
  cd "$cwd"
fi
base_pwd="$PWD"

export DEV_WORKFLOW_PLUGIN="$PLUGIN_DIR"
export DEV_WORKFLOW_TELEMETRY=0

_is_trivial_p2() {
  local wl="$1"
  [[ -f "$wl/INDEX.md" ]] && \
    grep -qE '☑[[:space:]]*P2|\[[xX]\][[:space:]]*P2' "$wl/INDEX.md" 2>/dev/null && \
    dw_index_is_trivial "$wl/INDEX.md"
}

# Seconds a bounded step may take without the whole hook passing its 25s host timeout.
_time_left() {
  local left=$((20 - SECONDS))
  [[ "$left" -lt "$1" ]] || left="$1"
  [[ "$left" -gt 0 ]] || left=1
  printf '%s' "$left"
}

# _spec_changes diff|names|new: what the recorded add/commit pathspecs would bring into
# this commit beyond the index: tracked diff, all file names, or new files (NUL
# separated). Names are repo-root relative. Subshell: it changes directory.
_spec_changes() (
  mode="$1" list="$commit_specs" here="$PWD"
  top="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
  # Neighbouring paths of one kind and directory share one git call: a call per path
  # outlasts the hook. `read` stays linear on a long list.
  # Git magic (exclude and friends) applies to its whole call and has many spellings:
  # never batch a list holding any, other than the plain ":/" added here.
  magic=0
  LC_ALL=C grep -qE $'\x1f:($|[^/]|/.)' < <(tr '\035' '\n' <<<"$list") && magic=1
  next=""
  exec 3<<<"$list"
  IFS= read -r -d $'\x1d' next <&3 || next=""
  while [[ -n "$next" ]]; do
    rec="$next"
    kind="${rec%%$'\x1f'*}"; rec="${rec#*$'\x1f'}"
    rawdir="${rec%%$'\x1f'*}"; paths=("${rec#*$'\x1f'}")
    head="$kind"$'\x1f'"$rawdir"$'\x1f'
    next=""
    while IFS= read -r -d $'\x1d' next <&3; do
      [[ "$magic" -eq 0 && "$next" == "$head"* ]] || break
      paths[${#paths[@]}]="${next#"$head"}"; next=""
    done
    dir="$(_dw_expand_tilde "$rawdir")"
    cd "$base_pwd" || exit 0
    [[ -n "$dir" ]] && { cd "$dir" 2>/dev/null || cd "$here"; }
    # An add in some other repository does not feed this commit.
    [[ "$(git rev-parse --show-toplevel 2>/dev/null)" == "$top" ]] || continue
    ignore=(--exclude-standard)
    [[ "$kind" == "F" ]] && ignore=()
    case "$mode" in
      diff) git -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ -U0 -- "${paths[@]}" 2>/dev/null || true ;;
      names)
        git -c core.quotePath=false diff --name-only -- "${paths[@]}" 2>/dev/null || true
        [[ "$kind" == "T" ]] || git -c core.quotePath=false ls-files --full-name -o ${ignore[@]+"${ignore[@]}"} -- "${paths[@]}" 2>/dev/null || true ;;
      new) [[ "$kind" == "T" ]] || git ls-files -z --full-name -o ${ignore[@]+"${ignore[@]}"} -- "${paths[@]}" 2>/dev/null || true ;;
    esac
  done
)

# _spec_bounded <diff|names>: sets spec_out. git per path can be slow, and a hook that
# times out lets the commit through, so give up in time and ask.
_spec_to() { _spec_changes "$1" >"$2"; }
_spec_bounded() {
  local out rc=0
  out="$(mktemp)"
  dw_run_bounded "$(_time_left "${DEV_WORKFLOW_HOOK_SCAN_SECONDS:-8}")" _spec_to "$1" "$out" || rc=$?
  spec_out="$(cat "$out")"; rm -f "$out"
  [[ "$rc" -ne 124 ]] || ask_out "dev-workflow: what this command adds for $ticket could not be checked in time. Check it yourself, or confirm commit anyway."
}

# _scan_new <out>: names of new files holding a secret. grep reads them directly, so the
# number of files needs no cap; the caller bounds the time.
_scan_new() {
  local top
  top="$(git rev-parse --show-toplevel)" || return 0
  _spec_changes new | { cd "$top" && LC_ALL=C xargs -0 grep -lsaE -e "$DW_SECRET_ERE" -- /dev/null; } >"$1" || true
}

if [[ "$has_push" -eq 1 ]]; then
  cd "$base_pwd"
  if [[ -n "$push_c" && -d "$push_c" ]]; then
    cd "$push_c"
  fi
  if resolve_ticket_worklog_from_cwd && [[ -d "$DEV_WORKFLOW_WORKLOG_DIR" ]]; then
    ticket="$DEV_WORKFLOW_TICKET_RESOLVED"
    worklog="$DEV_WORKFLOW_WORKLOG_DIR"
    if ! _is_trivial_p2 "$worklog"; then
      gate_rc=0
      dw_run_bounded "${DEV_WORKFLOW_HOOK_GATE_SECONDS:-18}" "$SCRIPT_DIR/check-gates.sh" "$ticket" --project "$DEV_WORKFLOW_PROJECT_SLUG_RESOLVED" --min G8 --strict || gate_rc=$?
      if [[ "$gate_rc" -eq 124 ]]; then
        ask_out "dev-workflow: gate G8 for $ticket did not finish in time. Run /dev-workflow:check $ticket G8 --strict yourself, or confirm push anyway."
      elif [[ "$gate_rc" -ne 0 ]]; then
        ask_out "dev-workflow: Ticket $ticket has not passed strict gate G8 (tests + clean git HEAD SHA) yet. Run /dev-workflow:check $ticket G8 --strict first, or confirm push anyway."
      fi
    fi
  fi
fi

if [[ "$has_commit" -eq 1 ]]; then
  cd "$base_pwd"
  if [[ -n "$commit_c" && -d "$commit_c" ]]; then
    cd "$commit_c"
  fi
  if resolve_ticket_worklog_from_cwd && [[ -d "$DEV_WORKFLOW_WORKLOG_DIR" ]]; then
    ticket="$DEV_WORKFLOW_TICKET_RESOLVED"
    worklog="$DEV_WORKFLOW_WORKLOG_DIR"

    # Secret scan runs for every lane (Trivial included). `commit -a/--all` also
    # commits tracked unstaged edits, so scan those too.
    staged_diff="$(git -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ --cached -U0 2>/dev/null || true)"
    if [[ "$commit_all" == "1" ]]; then
      staged_diff="$staged_diff
$(git -c core.quotePath=false diff --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ -U0 2>/dev/null || true)"
    fi
    if [[ -n "$commit_specs" ]]; then
      _spec_bounded diff
      staged_diff="$staged_diff
$spec_out"
    fi
    # Same carve-out as diff-hygiene.sh: in this plugin's own repo, the checker
    # sources, suites and fixtures quote the secret patterns on purpose.
    repo_top="$(git rev-parse --show-toplevel 2>/dev/null || true)"
    if [[ -n "$repo_top" && "$(cd "$repo_top" && pwd -P)" == "$(cd "$PLUGIN_DIR" && pwd -P)" ]]; then
      staged_diff="$(printf '%s\n' "$staged_diff" | awk '
        /^\+\+\+ / { skip = ($0 ~ /(^|\/)(bin\/(check-gates|hook-guard|diff-hygiene)\.sh|bin\/lib\/secrets\.sh|tests\/[^\/]+\.sh|fixtures\/.*)$/) }
        !skip { print }
      ')"
    fi
    new_hits=""
    if [[ -n "$commit_specs" ]]; then
      hits_file="$(mktemp)"; scan_rc=0
      dw_run_bounded "$(_time_left "${DEV_WORKFLOW_HOOK_SCAN_SECONDS:-8}")" _scan_new "$hits_file" || scan_rc=$?
      new_hits="$(cat "$hits_file")"; rm -f "$hits_file"
      if [[ -n "$repo_top" && "$(cd "$repo_top" && pwd -P)" == "$(cd "$PLUGIN_DIR" && pwd -P)" ]]; then
        new_hits="$(grep -vE '(^|/)(bin/(check-gates|hook-guard|diff-hygiene)\.sh|bin/lib/secrets\.sh|tests/[^/]+\.sh|fixtures/.*)$' <<<"$new_hits" || true)"
      fi
      if [[ "$scan_rc" -eq 124 ]]; then
        ask_out "dev-workflow: the new files this command adds for $ticket could not be scanned for secrets in time. Check them yourself, or confirm commit anyway."
      fi
    fi
    if [[ -n "$new_hits" ]] || LC_ALL=C grep -aqE "$DW_SECRET_ERE" < <(LC_ALL=C sed -nE '/^\+\+\+ (a\/|b\/|\/dev\/null)/d; s/^\+//p' <<<"$staged_diff"); then
      ask_out "dev-workflow: Potential secret/private key detected in the diff being committed for $ticket. Remove/redact before committing, or confirm commit anyway."
    fi

    if ! _is_trivial_p2 "$worklog"; then
      if [[ -f "$worklog/06-review-qa.md" ]]; then
        open_p0p1="$(awk -F'|' '
      { gsub(/\\\|/, "/") }
          /^##.*Code review findings/ { in_f=1; next }
          /^##[[:space:]]/ && in_f { in_f=0 }
          in_f && tolower($0) ~ /^\|[[:space:]]*(id|#)[[:space:]]*\|/ {
            for (i=1; i<=NF; i++) {
              h=$i; gsub(/^[[:space:]]+|[[:space:]]+$/, "", h); hl=tolower(h)
              if (hl ~ /^sev(erity)?$/) sc=i
              if (hl ~ /^(status|state)$/) st=i
            }
            next
          }
          in_f && sc && st && $0 ~ /^\|/ && $0 !~ /^\|([[:space:]:-]+\|)+[[:space:]]*$/ {
            sev=$sc; stat=$st
            gsub(/[`*]/, "", sev)
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", sev)
            gsub(/[`*]/, "", stat); gsub(/^[[:space:]]+|[[:space:]]+$/, "", stat)
            sev = tolower(sev)
            if (sev !~ /^p0\/p1\/p2$/ && match(sev, /(^|[^a-z0-9])p[012]([^a-z0-9]|$)/)) { sev = substr(sev, RSTART, RLENGTH); gsub(/[^p012]/, "", sev) }
            if ((tolower(sev)=="p0" || tolower(sev)=="p1") && tolower(stat) !~ /^(fixed|skipped|deferred)$/) c++
          }
          END { print c+0 }
        ' "$worklog/06-review-qa.md" 2>/dev/null || echo 0)"
        # check-gates owns the waiver rules (fields, expiry, PM note).
        if [[ "${open_p0p1:-0}" -gt 0 ]] && grep -qE '^[[:space:]]*-[[:space:]]*G7' "$worklog/INDEX.md" 2>/dev/null; then
          gates_out="$(mktemp)"
          dw_run_bounded "$(_time_left "${DEV_WORKFLOW_HOOK_GATE_SECONDS:-8}")" bash -c '"$@" >"$0" 2>&1' "$gates_out" \
            "$SCRIPT_DIR/check-gates.sh" "$ticket" --project "$DEV_WORKFLOW_PROJECT_SLUG_RESOLVED" --min G7 || true
          if grep -qE 'G7 WAIVED:.*OPEN' "$gates_out" && ! grep -qE 'G7 FAIL:.*OPEN' "$gates_out"; then
            open_p0p1=0
          fi
          rm -f "$gates_out"
        fi
        if [[ "${open_p0p1:-0}" -gt 0 ]]; then
          ask_out "dev-workflow: $ticket still has $open_p0p1 unresolved P0/P1 finding(s) in 06-review-qa.md. Run /dev-workflow:fix $ticket first, or confirm commit anyway."
        fi
      fi
      is_p0p1=0
      if [[ -f "$worklog/02-spec.md" ]] && grep -qE '(☑|\[[xX]\])[[:space:]]*P[01]([^[:alnum:]]|$)' "$worklog/02-spec.md" 2>/dev/null; then
        is_p0p1=1
      elif [[ -f "$worklog/INDEX.md" ]] && grep -qE '(☑|\[[xX]\])[[:space:]]*P[01]([^[:alnum:]]|$)' "$worklog/INDEX.md" 2>/dev/null; then
        is_p0p1=1
      fi
      # The Refactor shortcut skips CONFIRM G3, but not for P0.
      refactor_exempt=0
      if grep -qE '(☑|\[[xX]\])[[:space:]]*Refactor' "$worklog/INDEX.md" 2>/dev/null && \
         ! grep -qE '(☑|\[[xX]\])[[:space:]]*P0([^[:alnum:]]|$)' "$worklog/02-spec.md" "$worklog/INDEX.md" 2>/dev/null; then
        refactor_exempt=1
      fi
      if [[ "$is_p0p1" -eq 1 && "$refactor_exempt" -eq 0 ]]; then
        g3_ok=1
        grep -qE "CONFIRM G3:[[:space:]]*$ticket[[:space:]]+" "$worklog/INDEX.md" 2>/dev/null || g3_ok=0
        [[ -f "$worklog/03b-human-confirm.md" ]] || g3_ok=0
        if grep -qE '(☑|\[[xX]\])[[:space:]]*P0([^[:alnum:]]|$)' "$worklog/02-spec.md" "$worklog/INDEX.md" 2>/dev/null; then
          grep -qE "CONFIRM G3-PM:[[:space:]]*$ticket[[:space:]]+" "$worklog/INDEX.md" 2>/dev/null || g3_ok=0
        fi
        if [[ "$g3_ok" -eq 0 ]]; then
          spec_out=""
          [[ -z "$commit_specs" ]] || _spec_bounded names
          staged_code="$({ git diff --cached --name-only 2>/dev/null; [[ "$commit_all" == "1" ]] && git diff --name-only 2>/dev/null; printf '%s\n' "$spec_out"; } | grep -vE '(^|/)(worklogs/|\.workspaces/|README|CHANGELOG|docs/|.*\.md$)' || true)"
          if [[ -n "$staged_code" ]]; then
            ask_out "dev-workflow: P0/P1 ticket $ticket has staged code before CONFIRM G3 is recorded. Run /dev-workflow:confirm $ticket first, or confirm commit anyway."
          fi
        fi
      fi
    fi
  fi
fi

allow_out
