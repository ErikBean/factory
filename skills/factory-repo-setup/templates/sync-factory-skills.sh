#!/usr/bin/env bash
# Copies the factory's stage skills from a factory-skills checkout into this
# repo, and records the commit they came from in .agents/factory-skills.json.
#
# Usage: scripts/sync-factory-skills.sh <path to factory-skills checkout>
#
# The skills land in .agents/skills/, with links from .claude/skills/ so
# Claude Code finds them too. factory-repo-setup isn't copied: a repo only
# needs it once. The stage agent definitions for Claude Code, from
# factory-orchestrator/claude-code/agents/, are copied to .claude/agents/, so
# the orchestrator can spawn each stage with only the tools it needs. Commit
# the result.
#
# Claude Code's sandbox doesn't let commands write .claude/skills or
# .claude/agents (factory#7), so run this yourself, in a terminal tab outside
# the agent's sandbox.
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <path to factory-skills checkout>" >&2
  exit 2
fi

src="$(cd "$1" && pwd)"
root="$(git rev-parse --show-toplevel)"

if [ ! -d "$src/skills/factory-orchestrator" ]; then
  echo "No factory skills in $src/skills" >&2
  exit 1
fi

# A pin is only useful if the commit it names holds exactly what was copied.
if [ -n "$(git -C "$src" status --porcelain -- skills)" ]; then
  echo "$src has uncommitted changes under skills/. Commit them first." >&2
  exit 1
fi

commit="$(git -C "$src" rev-parse HEAD)"
remote="$(git -C "$src" remote get-url origin 2>/dev/null || echo "")"

agents="$src/skills/factory-orchestrator/claude-code/agents"

# Check .claude is writable before removing anything, so a refused write
# doesn't leave the repo half synced.
for dir in "$root/.agents/skills" "$root/.claude/skills" "$root/.claude/agents"; do
  if ! mkdir -p "$dir" 2>/dev/null || ! touch "$dir/.sync-check" 2>/dev/null; then
    echo "Can't write $dir. Claude Code's sandbox protects .claude/ (factory#7):" >&2
    echo "run this in a terminal tab outside the agent's sandbox." >&2
    exit 1
  fi
  rm -f "$dir/.sync-check"
done

# Drop the previous copy, so skills and agents removed upstream go away here too.
rm -rf "$root"/.agents/skills/factory-* "$root"/.claude/skills/factory-* "$root"/.claude/agents/factory-*.md

names=()
for dir in "$src"/skills/factory-*/; do
  name="$(basename "$dir")"
  [ "$name" = "factory-repo-setup" ] && continue
  cp -R "${dir%/}" "$root/.agents/skills/$name"
  ln -s "../../.agents/skills/$name" "$root/.claude/skills/$name"
  names+=("\"$name\"")
done

agent_count=0
if [ -d "$agents" ]; then
  for file in "$agents"/factory-*.md; do
    [ -e "$file" ] || continue
    cp "$file" "$root/.claude/agents/"
    agent_count=$((agent_count + 1))
  done
fi
# Leave no empty folder behind for a factory without agent definitions.
rmdir "$root/.claude/agents" 2>/dev/null || true

list="$(IFS=,; echo "${names[*]}")"
cat > "$root/.agents/factory-skills.json" <<JSON
{
  "source": "$remote",
  "commit": "$commit",
  "skills": [${list//,/, }]
}
JSON

echo "Synced ${#names[@]} skills and $agent_count agent definitions from ${remote:-$src} at ${commit:0:7}"
