#!/usr/bin/env bash
# Tests for the Claude Code agent definitions in
# skills/factory-orchestrator/claude-code/agents/: one per stage skill the
# orchestrator spawns, each preloading its own skill, with a tool list and
# no model or effort, so the orchestrator's `agents` settings decide those.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"

python3 -I - "$root" <<'PY'
import pathlib, re, sys

root = pathlib.Path(sys.argv[1])
agents = root / "skills/factory-orchestrator/claude-code/agents"
failures = []

def fail(msg):
    failures.append(msg)

def frontmatter(path):
    text = path.read_text()
    m = re.match(r"---\n(.*?)\n---\n(.*)", text, re.S)
    if not m:
        fail(f"{path.name}: no front matter")
        return {}, ""
    fields, key = {}, None
    for line in m.group(1).splitlines():
        item = re.match(r"\s+- (.+)", line)
        if item and key:
            fields.setdefault(key, []).append(item.group(1).strip())
            continue
        kv = re.match(r"([A-Za-z]+):\s*(.*)", line)
        if not kv:
            fail(f"{path.name}: can't read front matter line {line!r}")
            continue
        key, value = kv.group(1), kv.group(2).strip()
        fields[key] = value if value else []
    return fields, m.group(2)

# Every stage skill the orchestrator spawns, which is every synced factory
# skill but the orchestrator itself.
stages = sorted(
    p.name for p in (root / "skills").glob("factory-*")
    if p.is_dir() and p.name not in ("factory-orchestrator", "factory-repo-setup")
)
defined = sorted(p.stem for p in agents.glob("*.md"))
if defined != stages:
    fail(f"definitions {defined} don't match the stage skills {stages}")

read_only = {"factory-reviewer", "factory-verifier"}
editing = {"Edit", "Write", "NotebookEdit"}

for path in sorted(agents.glob("*.md")):
    f, body = frontmatter(path)
    name = path.stem
    if f.get("name") != name:
        fail(f"{path.name}: name {f.get('name')!r} isn't the file name")
    if not f.get("description"):
        fail(f"{path.name}: no description")
    if f.get("skills") != [name]:
        fail(f"{path.name}: skills {f.get('skills')!r} should preload only {name}")
    if not (root / "skills" / name / "SKILL.md").exists():
        fail(f"{path.name}: no skill {name} to preload")
    for key in ("model", "effort"):
        if key in f:
            fail(f"{path.name}: sets {key}, which the orchestrator passes from `agents`")
    tools = [t.strip() for t in f.get("tools", "").split(",") if t.strip()] if isinstance(f.get("tools"), str) else []
    if not tools:
        fail(f"{path.name}: no tools list, so it would get every tool")
    if "Agent" in tools or "Skill" in tools:
        fail(f"{path.name}: lists Agent or Skill; stages spawn no agents, and their skill is preloaded")
    if name in read_only:
        if editing & set(tools):
            fail(f"{path.name}: a read-only stage lists {sorted(editing & set(tools))}")
        if not any(t.startswith("mcp__") and ("Browser" in t or "chrome" in t) for t in tools):
            fail(f"{path.name}: no browser tools for the rendered dev check")
    elif "Bash" not in tools:
        fail(f"{path.name}: no Bash")
    if f"`{name}` skill" not in body:
        fail(f"{path.name}: the body doesn't name the {name} skill")

for msg in failures:
    print(f"FAIL {msg}")
if failures:
    sys.exit(1)
print(f"ok   {len(defined)} agent definitions")
PY
