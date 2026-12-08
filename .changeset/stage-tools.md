---
"@favabean/factory-cdk": patch
---

In Claude Code, the factory spawns each stage as its own agent type, with only the tools that stage needs, instead of as a general-purpose agent with every tool and MCP server loaded ([#60](https://github.com/ErikBean/factory/issues/60)). The reviewer and verifier read, run commands and use a browser; spec, red and green read, edit and run commands; the releaser edits only to tick tasks; the observer writes outside the repo. Each definition preloads its stage's skill and sets no model or effort, so the `agents:` settings still decide those. In a scratch app, a sub agent started at about 7,400 to 9,300 tokens instead of about 22,700, before loading its skill.

`scripts/sync-factory-skills.sh` now copies the definitions into `.claude/agents/factory-*.md`, which it owns and replaces on each run. It stops before changing anything when it can't write `.claude/`, as in Claude Code's sandbox, and says to run it in a terminal outside the sandbox. An app that doesn't have the definitions works as before: the orchestrator spawns the general-purpose agent for any stage whose agent type it can't find.

To use them, an app copies `template/scripts/sync-factory-skills.sh` from the release over its own `scripts/sync-factory-skills.sh`, re-syncs from a terminal outside the agent's sandbox, and commits `.claude/agents/` with the skills.
