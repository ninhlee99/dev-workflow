#!/usr/bin/env bash
# Rebuild hosts/antigravity bundle (Antigravity CLI: agy plugin install).
# agy rejects symlinks pointing outside the plugin root, so stage real copies
# of bin/, references/, templates/, and skills/ inside hosts/antigravity/ while
# keeping intra-bundle relative symlinks (../../references, ../../templates).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DEST="$ROOT/hosts/antigravity"
mkdir -p "$DEST"
rm -rf "$DEST/skills" "$DEST/bin" "$DEST/references" "$DEST/templates" "$DEST/commands" "$DEST/flat-skills" "$DEST/rules" "$DEST/agents" "$DEST/assets" "$DEST/hooks.json"
cp -R "$ROOT/bin" "$DEST/bin"
cp -R "$ROOT/references" "$DEST/references"
cp -R "$ROOT/templates" "$DEST/templates"
cp -R "$ROOT/skills" "$DEST/skills"
# _vendor (tdd, grilling) is installed separately and only when missing, by
# install.sh install_vendored_skills_if_missing — never shadow a user's own copy.
rm -rf "$DEST/skills/_vendor"
[[ -d "$ROOT/assets" ]] && cp -R "$ROOT/assets" "$DEST/assets"
[[ -d "$ROOT/rules" ]] && cp -R "$ROOT/rules" "$DEST/rules"
if [[ -d "$ROOT/agents" ]]; then
  mkdir -p "$DEST/agents"
  for a in "$ROOT/agents"/*.md; do
    bash "$DEST/agy-agent.sh" "$a" >"$DEST/agents/$(basename "$a")"
  done
fi
[[ -f "$ROOT/hooks.json" ]] && cp "$ROOT/hooks.json" "$DEST/hooks.json"
for d in "$DEST/skills"/*; do
  [[ -d "$d" ]] || continue
  [[ "$(basename "$d")" == "_vendor" ]] && continue
  rm -rf "$d/references" "$d/templates"
  ln -sfn ../../references "$d/references"
  ln -sfn ../../templates "$d/templates"
done
# Also expose flat skill entrypoints for IDE global skills path (optional)
mkdir -p "$DEST/flat-skills"
for s in "$DEST/skills"/*/SKILL.md; do
  [[ -f "$s" ]] || continue
  name="$(basename "$(dirname "$s")")"
  [[ "$name" == "_vendor" ]] && continue
  ln -sfn "../skills/${name}/SKILL.md" "$DEST/flat-skills/${name}.md"
done
echo "Antigravity bundle ready: $DEST"
echo "Install: agy plugin install \"$DEST\""
echo "Or IDE skills: npx path copy skills → ~/.gemini/antigravity/skills (see MARKETPLACE.md)"
