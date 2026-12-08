# Running the factory in Claude Code

The factory's skills don't depend on one runtime. This file holds what's specific to Claude Code: the agent definitions each stage runs as, and how to spawn them.

## Stage agent types

Each stage has an agent definition in [`../claude-code/agents/`](../claude-code/agents), with only the tools its role needs. `scripts/sync-factory-skills.sh` copies them into the app's `.claude/agents/` along with the skills. A general-purpose agent loads every tool and MCP server the session has, and starts each spawn with all of their descriptions in its context.

| Stage | Agent type | Tools |
| --- | --- | --- |
| spec | `factory-spec-writer` | Read, Edit, Write, Bash, WebFetch for `research` URLs |
| red | `factory-test-writer` | Read, Edit, Write, Bash |
| green | `factory-implementer` | Read, Edit, Write, Bash |
| review | `factory-reviewer` | Read, Bash, WebFetch, ToolSearch, browser |
| verify | `factory-verifier` | Read, Bash, WebFetch, ToolSearch, browser |
| ship | `factory-releaser` | Read, Edit (to tick tasks), Bash (git, `gh`, `openspec`) |
| observer | `factory-observer` | Read, Write, Edit, Bash, for its notes and bundle outside the repo |

Every definition also lists Grep and Glob, which some Claude Code builds have and others replace with search through Bash. Claude Code skips a listed tool the session doesn't have.

- **The skill is preloaded.** Each definition names its stage's skill under `skills:`, so the agent starts with it and needs no Skill tool.
- **No model or effort.** The definitions set neither, so the `model` and `effort` you pass on the Agent tool call, resolved from `agents` in the config, decide them, as with a general-purpose agent. Without them, the agent runs on the conversation's model and effort.
- **Bash isn't narrowed by command.** A definition can only give or withhold the whole tool. That the reviewer and verifier only read, and that the releaser runs git, `gh` and `openspec`, is the skills' rule, as it was before.
- **The browser.** The reviewer and verifier list every browser family a session may have: the desktop app's built-in pane (`mcp__Claude_Browser__*`), the same pane from a cloud session linked to the human's computer (`mcp__remote-devices__Claude_Browser__*`), and Claude in Chrome (`mcp__claude-in-chrome__*`). Claude Code skips the families the session doesn't have. With none, the reviewer uses headless Chromium through Bash, or says in its Evidence why it couldn't check the rendered site.

## Spawning a stage

Use the Agent tool with `subagent_type` set to the stage's agent type, and `model` and `effort` set as `agents` resolves them, where they're set. The prompt is the same as for any runtime, starting with "You are the `<agent>` in a software factory. Use the `<skill>` skill."

The Agent tool's description lists the agent types the session has. Check it for the `factory-*` types in step 1, and put the result in the plan's `Agents:` line, such as `as factory-* agent types` or `as general-purpose: .claude/agents/ not synced`. If a stage's type is missing, spawn `general-purpose` for it, as before these definitions existed: the run works the same, at a higher cost per spawn. That happens when the app hasn't re-synced since its factory release added them, when its sync script predates them, or when the factory runs outside an app.

Claude Code reads `.claude/agents/` in the project, and in the folders above it up to the repository root, ahead of `~/.claude/agents/`. It notices a new or changed definition within seconds, with no restart.

## Syncing in the sandbox

Claude Code's sandbox doesn't let commands write `.claude/agents/`, `.claude/skills/`, `.claude/commands/`, `.claude/hooks/` or `.claude/settings.json` (factory#7). An agent can't run `scripts/sync-factory-skills.sh` there, and the script stops before changing anything when it can't write them. Ask the human to run it in a Terminal tab outside the sandbox, from the app's root:

```bash
scripts/sync-factory-skills.sh <factory checkout>
```

Then commit `.agents/`, `.claude/skills/` and `.claude/agents/` together.

## Changing a stage's tools

Change the definition in the factory, not the app's copy: the next sync replaces every `.claude/agents/factory-*.md`. Tools aren't a config setting. If a repo ever needs to change a stage's tools, the setting would sit beside `model` and `effort` in that stage's `agents` entry, as [config.md](config.md) says.
