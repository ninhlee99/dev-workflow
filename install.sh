#!/usr/bin/env bash
# Install dev-workflow for one coding agent, or all supported agents.
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAGES=(start learning coaching spec clarify confirm plan build review fix test check ship audit status clean evolve feedback)
VENDORED_SKILLS=(grilling tdd)
TARGET_HOST="claude"
TARGET_EXPLICIT=0
PROJECT_CLAUDE_CMDS="${DEV_WORKFLOW_PROJECT_CLAUDE_COMMANDS:-}"

usage() {
  cat <<'EOF'
Usage: bash install.sh [--claude|--cursor|--codex|--agy|--all]
       bash install.sh [--host|--agent] claude|cursor|codex|antigravity|all

Default: claude

Options:
  --claude               Install only for Claude Code
  --cursor               Install only for Cursor
  --codex                Install only for Codex
  --agy, --antigravity   Install only for Antigravity
  --all                  Install for every supported coding agent
  --host, --agent <name>  Install only that coding agent, or all
  --list-hosts            Print supported coding agents
  -h, --help              Show this help

Examples:
  bash install.sh                         # Claude only
  bash install.sh --cursor                # Cursor only
  bash install.sh --codex                 # Codex only
  bash install.sh --agy                   # Antigravity only
  bash install.sh --all                   # Every supported agent
EOF
}

select_target() {
  local requested="$1"
  if [[ "$TARGET_EXPLICIT" -eq 1 && "$TARGET_HOST" != "$requested" ]]; then
    echo "ERROR: conflicting install targets '$TARGET_HOST' and '$requested'; choose exactly one target" >&2
    usage >&2
    exit 2
  fi
  TARGET_HOST="$requested"
  TARGET_EXPLICIT=1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --host|--agent)
      [[ $# -ge 2 ]] || { echo "ERROR: $1 requires a host" >&2; usage >&2; exit 2; }
      select_target "$2"
      shift 2
      ;;
    --claude) select_target claude; shift ;;
    --cursor) select_target cursor; shift ;;
    --codex) select_target codex; shift ;;
    --agy|--antigravity) select_target antigravity; shift ;;
    --all) select_target all; shift ;;
    --list-hosts)
      echo "claude cursor codex antigravity all"
      exit 0
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    claude|cursor|codex|antigravity|all)
      select_target "$1"
      shift
      ;;
    *)
      echo "ERROR: unsupported host '$1'" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$TARGET_HOST" in
  claude|cursor|codex|antigravity|all) ;;
  *) echo "ERROR: unsupported host '$TARGET_HOST'" >&2; usage >&2; exit 2 ;;
esac

PKG_VER="$(sed -nE 's/.*"version"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$PLUGIN_DIR/plugin.json" 2>/dev/null | head -1)"
echo "==> Plugin: $PLUGIN_DIR (v${PKG_VER:-unknown})"
echo "==> Target: $TARGET_HOST"

if [[ "$TARGET_HOST" == "antigravity" || "$TARGET_HOST" == "all" ]]; then
  command -v agy >/dev/null 2>&1 || {
    echo "ERROR: agy CLI not found; no host was installed" >&2
    exit 1
  }
fi

prepare_source() {
  local s local_dest
  for _bin in check-gates.sh check-workspace.sh clean-worklog.sh pilot-score.sh experience-log.sh evolve-eval.sh mini-task.sh worklog-init.sh diff-hygiene.sh hook-session.sh hook-guard.sh hook-stop.sh; do
    if [[ -f "$PLUGIN_DIR/bin/$_bin" ]]; then
      chmod +x "$PLUGIN_DIR/bin/$_bin"
    fi
  done

  for s in "${STAGES[@]}"; do
    local_dest="$PLUGIN_DIR/skills/$s"
    [[ -d "$local_dest" ]] || { echo "ERROR: missing skill directory $local_dest" >&2; exit 1; }
    [[ -f "$local_dest/SKILL.md" ]] || { echo "ERROR: missing $local_dest/SKILL.md" >&2; exit 1; }
    rm -rf "$local_dest/references" "$local_dest/templates"
    ln -sfn ../../references "$local_dest/references"
    ln -sfn ../../templates "$local_dest/templates"
  done
}

# The installer only creates symlinks and files. A real directory is someone's data
# unless it is empty or an old thin pointer (nothing in it but SKILL.md).
foreign_dir() {
  [[ -d "$1" && ! -L "$1" && -n "$(ls -A "$1")" && "$(ls -A "$1")" != "SKILL.md" ]]
}

# Remove an old host-dir entry; returns 1 when it must be left in place.
remove_entry() {
  if foreign_dir "$1"; then
    echo "  WARNING: preserved directory the installer did not create: $1" >&2
    return 1
  fi
  rm -rf "$1"
}

install_stage_links() {
  local dest_root="$1" label="$2" s src dest
  mkdir -p "$dest_root"
  for s in "${STAGES[@]}"; do
    src="$PLUGIN_DIR/skills/$s"
    dest="$dest_root/dev-workflow-$s"
    remove_entry "$dest" || continue
    ln -sfn "$src" "$dest"
    echo "  [$label] dev-workflow-$s -> $src"
  done
  remove_entry "$dest_root/dev-workflow-qa" || true
  remove_entry "$dest_root/dev-workflow-decompose" || true
}

# Slash commands are generated from skills/ — the plugin ships no commands/ dir.
# Claude Code namespaces plugin skills itself (/dev-workflow:<stage>), so a
# plugin commands/ dir or per-stage user commands only duplicate every entry.
# Claude therefore gets just the bare /dev-workflow entry alias; Cursor, which
# does not load the plugin, also gets one /dev-workflow:<stage> per stage.
remove_stale_commands() {
  local dest="$1" f
  shopt -s nullglob
  for f in "$dest"/dev-workflow.md "$dest"/dev-workflow:*.md "$dest"/dev-workflow-*.md; do
    rm -f "$f"
  done
  shopt -u nullglob
}

skill_pointer() {
  local stage="$1" sdir="$PLUGIN_DIR/skills/$1"
  printf 'Read `%s/SKILL.md` with the Read tool and follow it; read every file it names relative to `%s/` (e.g. `references/x.md` is `%s/references/x.md`). The plugin directory (DEV_WORKFLOW_PLUGIN) is `%s`; set it when running its scripts, e.g. `DEV_WORKFLOW_PLUGIN=%s %s/bin/check-workspace.sh`.\n' \
    "$sdir" "$sdir" "$sdir" "$PLUGIN_DIR" "$PLUGIN_DIR" "$PLUGIN_DIR"
}

write_command() {
  local file="$1" stage="$2" desc="$3" hint
  hint="$(grep -m1 '^argument-hint:' "$PLUGIN_DIR/skills/$stage/SKILL.md" || true)"
  {
    echo "---"
    echo "description: \"$desc\""
    [[ -n "$hint" ]] && echo "$hint"
    echo "---"
    echo
    echo "Arguments: \$ARGUMENTS"
    echo
    skill_pointer "$stage"
  } >"$file"
}

install_entry_command() {
  local dest="$1" label="$2"
  mkdir -p "$dest"
  remove_stale_commands "$dest"
  write_command "$dest/dev-workflow.md" start "Default entry point: analyze once, ask once, run to the first real stop."
  echo "  [$label] dev-workflow.md"
}

install_stage_commands() {
  local dest="$1" label="$2" s
  install_entry_command "$dest" "$label"
  for s in "${STAGES[@]}"; do
    write_command "$dest/dev-workflow:$s.md" "$s" "dev-workflow $s stage."
  done
  echo "  [$label] dev-workflow:<stage>.md x${#STAGES[@]}"
}

install_vendored_skill_if_missing() {
  local name="$1"
  local dest_root="$2"
  local label="$3"
  local dest="$dest_root/$name"
  local vendor_src="$PLUGIN_DIR/skills/_vendor/$name"
  if [[ -e "$dest" || -L "$dest" ]]; then
    echo "  [$label] $name already present, skipping"
    return
  fi
  [[ -d "$vendor_src" ]] || { echo "  [$label] WARNING: no vendored copy of $name, skipping" >&2; return; }
  mkdir -p "$dest_root"
  ln -sfn "$vendor_src" "$dest"
  echo "  [$label] installed $name (vendored by dev-workflow)"
}

install_vendored_skills_if_missing() {
  local dest_root="$1" label="$2" name
  for name in "${VENDORED_SKILLS[@]}"; do
    install_vendored_skill_if_missing "$name" "$dest_root" "$label"
  done
}

# ln -sfn onto a real directory would nest a link inside it (self-link when the
# clone already lives there), so leave real directories alone.
link_plugin() {
  local dest="$1"
  if [[ -d "$dest" && ! -L "$dest" ]]; then
    if [[ "$(cd "$dest" && pwd -P)" != "$(cd "$PLUGIN_DIR" && pwd -P)" ]]; then
      echo "  WARNING: $dest is a real directory, not linked; remove it and rerun install" >&2
    fi
    return 0
  fi
  ln -sfn "$PLUGIN_DIR" "$dest"
}

install_claude() {
  echo "==> Claude Code"
  mkdir -p "$HOME/.claude/skills" "$HOME/.claude/plugins" "$HOME/.claude/commands" "$HOME/.claude/agents"
  link_plugin "$HOME/.claude/skills/dev-workflow-plugin"
  link_plugin "$HOME/.claude/plugins/dev-workflow"
  local af aname ctools
  for af in "$PLUGIN_DIR"/agents/*.md; do
    [[ -f "$af" ]] || continue
    aname="$(basename "$af")"
    case "$aname" in
      reviewer.md) ctools="Read, Bash, SendMessage" ;;
      builder.md)  ctools="Read, Edit, Write, Bash, SendMessage" ;;
      *)           ctools="Read, Edit, Write, Bash, Agent, SendMessage" ;;
    esac
    # Strip Antigravity-only frontmatter and translate tool names for Claude Code subagent format
    awk -v ctools="$ctools" '
      /^subagent:|^mainAgent:/ { next }
      /^tools:/ { print "tools: " ctools; next }
      { print }
    ' "$af" >"$HOME/.claude/agents/dev-workflow-$aname"
  done
  install_entry_command "$HOME/.claude/commands" "claude-command"
  if [[ -n "$PROJECT_CLAUDE_CMDS" ]]; then
    install_entry_command "$PROJECT_CLAUDE_CMDS" "project-claude-command"
  fi
  install_vendored_skills_if_missing "$HOME/.claude/skills" "claude-skill"
  echo "  Reload plugins, then run /dev-workflow:status"
}

install_cursor() {
  echo "==> Cursor"
  mkdir -p "$HOME/.cursor/commands" "$HOME/.cursor/skills"
  install_stage_commands "$HOME/.cursor/commands" "cursor-command"
  remove_entry "$HOME/.cursor/skills/dev-workflow" || true
  install_stage_links "$HOME/.cursor/skills" "cursor-skill"
  install_vendored_skills_if_missing "$HOME/.cursor/skills" "cursor-skill"
  echo "  Restart/reload Cursor, then run /dev-workflow:status"
}

install_codex_marketplace_seed() {
  local marketplace_root="$HOME/.agents/plugins"
  local marketplace="$marketplace_root/marketplace.json"
  mkdir -p "$marketplace_root/plugins"
  link_plugin "$marketplace_root/plugins/dev-workflow"
  if [[ ! -f "$marketplace" ]]; then
    cat >"$marketplace" <<'EOF'
{
  "name": "personal",
  "interface": { "displayName": "Personal" },
  "plugins": [
    {
      "name": "dev-workflow",
      "source": { "source": "local", "path": "./plugins/dev-workflow" },
      "policy": { "installation": "AVAILABLE", "authentication": "ON_INSTALL" },
      "category": "Productivity"
    }
  ]
}
EOF
    echo "  [codex] created personal marketplace seed"
  else
    echo "  [codex] preserved existing personal marketplace"
  fi
}

install_codex() {
  echo "==> Codex"
  mkdir -p "$HOME/.codex/skills" "$HOME/.codex/plugins"
  install_stage_links "$HOME/.codex/skills" "codex-skill"
  install_vendored_skills_if_missing "$HOME/.codex/skills" "codex-skill"
  link_plugin "$HOME/.codex/plugins/dev-workflow"
  install_codex_marketplace_seed
  echo "  Start a new Codex task so the refreshed skills are discovered"
}

install_antigravity() {
  echo "==> Antigravity"
  bash "$PLUGIN_DIR/hosts/antigravity/rebuild.sh"
  agy plugin validate "$PLUGIN_DIR/hosts/antigravity"
  agy plugin install "$PLUGIN_DIR/hosts/antigravity"
  install_vendored_skills_if_missing "$HOME/.gemini/config/skills" "antigravity-skill"
  echo "  Restart/reload Antigravity, then run /dev-workflow:status"
}

prepare_source

case "$TARGET_HOST" in
  claude) install_claude ;;
  cursor) install_cursor ;;
  codex) install_codex ;;
  antigravity) install_antigravity ;;
  all)
    install_claude
    install_cursor
    install_codex
    install_antigravity
    ;;
esac

echo "==> Done: $TARGET_HOST"
echo "    Full guide: $PLUGIN_DIR/docs/INSTALL.md"
