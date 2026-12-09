# @favabean/factory-cdk

## 0.4.0

### Minor Changes

- 5c84d55: The factory and its apps move to Node.js 26, the active LTS, from 24, which is now in maintenance ([#49](https://github.com/ErikBean/factory/issues/49), [#68](https://github.com/ErikBean/factory/pull/68)). The types and the runtime move together, so code can't type-check against APIs the runtime lacks:
  
  - The factory's own `.nvmrc` and the template's are `26`. The reusable workflows (`app-ci`, `app-deploy`, `app-dev-cleanup`, `app-prod-diff`) read the app's `.nvmrc`, so an app's CI and deploys run on 26 once it changes its own.
  - `@types/node` is `^26` in the library and the template.
  - `FunctionUrlSite`'s function runs on Lambda's `nodejs26.x` runtime instead of `nodejs24.x`.
  - The template's Dependabot ignores major updates to `@types/node`, as it does minor and major updates to `aws-cdk-lib`, so it doesn't propose types ahead of the runtime. A factory release moves the major.
  - `platform/client/machine.env.example` installs Node.js 26 (`NODE_MAJOR=26`). On an existing machine, set it in `config.local/machine.env` and re-run `platform/client/setup-dev-machine.sh tools`.
  
  **Upgrading:** set `.nvmrc` to `26`, set `@types/node` to `^26` in `package.json` and run `npm install` for the lockfile, and add the `@types/node` major-update ignore to `.github/dependabot.yml` from the template. An app with a `FunctionUrlSite` gets the `nodejs26.x` Lambda runtime on its next deploy, with no code change; check `dev` after deploying.

## 0.3.4

### Patch Changes

- `app-deploy.yml` and `app-dev-cleanup.yml` use `aws-actions/configure-aws-credentials` 6.3.1, up from 6.3.0 ([#63](https://github.com/ErikBean/factory/pull/63), from Dependabot).
- 838b260: The factory skills take in what building clams-casino's first version taught (#50 to #57, and #8's worktree notes):
  
  - Review checks the rendered `dev` site in a browser and lists a device checklist, which the human runs at ship. Questions settled on a device are asked on their own.
  - A review fix that changes behavior goes to the spec writer, then red, then green.
  - `tasks.md` names the existing tests each group may change, and red's gate checks that only those changed. Guard and negative tests may pass at red when they're labelled and shown to fail. Green changes no test.
  - The spec writer and the releaser check the merged specs with `openspec validate --specs --strict`, and Reasoning lines go after a requirement's scenarios.
  - The releaser opens the pull request before archiving, so `(ship)` tasks can record its link.
  - The orchestrator watches suite time at every gate, against the new `tdd.suite_budget`.
  - The observer records the run's starting request, and its write runs outside a worktree.
  - The test writer checks passability in a copy of the repo.
  
  Apps take it by syncing the skills ([#59](https://github.com/ErikBean/factory/pull/59)).
- f78ec77: The factory config takes an `agents:` key that sets the model and effort for each stage's sub agents. An entry is either a model name or a `{ model, effort }` pair, and a `default` entry covers stages that don't set their own. The orchestrator passes these settings when it spawns each stage, and offers stronger ones when a stage keeps failing its gate. It reports each stage's settings and usage, and tells the human to start each run in a new conversation. The observer runs once per stage rather than after every gate check, and records each stage's settings and usage. Apps take it by syncing the skills. With no `agents:` key, every stage runs on the runtime's defaults, as before ([#58](https://github.com/ErikBean/factory/pull/58)).
- 74d9d62: In Claude Code, the factory spawns each stage as its own agent type, with only the tools that stage needs, instead of as a general-purpose agent with every tool and MCP server loaded ([#65](https://github.com/ErikBean/factory/pull/65), for [#60](https://github.com/ErikBean/factory/issues/60)). The reviewer and verifier read, run commands and use a browser; spec, red and green read, edit and run commands; the releaser edits only to tick tasks; the observer writes outside the repo. Each definition preloads its stage's skill and sets no model or effort, so the `agents:` settings still decide those. In a scratch app, a stage agent started at about 7,400 to 9,300 tokens with its skill loaded, against about 27,900 for a general-purpose agent with the reviewer's skill.
  
  `scripts/sync-factory-skills.sh` now copies the definitions into `.claude/agents/factory-*.md`, which it owns and replaces on each run. It stops before changing anything when it can't write `.claude/`, as in Claude Code's sandbox, and says to run it in a terminal outside the sandbox. An app that doesn't have the definitions works as before: the orchestrator spawns the general-purpose agent for any stage whose agent type it can't find.
  
  To use them, an app copies `template/scripts/sync-factory-skills.sh` from the release over its own `scripts/sync-factory-skills.sh`, re-syncs from a terminal outside the agent's sandbox, and commits `.claude/agents/` with the skills.

## 0.3.3

### Patch Changes

- 821b061: Adds a `research` key to `factory.config.yaml`: where an app's research lives, as a folder in a knowledge bundle. The spec stage reads it and proposes requirements from its recommendations, each citing its source; the orchestrator lists them at the spec review, where the human decides; and the reviewer checks the code follows them. The template and `factory-repo-setup` ask for it. Apps that don't set it are unaffected ([#35](https://github.com/ErikBean/factory/pull/35)).

## 0.3.2

### Patch Changes

- 5c89ab8: Adds `FunctionUrlSite`: a static site served over HTTPS by a Lambda function URL, with no CloudFront or S3, for accounts AWS hasn't verified for CloudFront yet. It takes the same props as `StaticSite`; switching between them changes the site's URL. The account runbook and `factory-repo-setup` say when to use it. ([#33](https://github.com/ErikBean/factory/pull/33))
- [`PUBLIC-API.md`](https://github.com/ErikBean/factory/blob/main/PUBLIC-API.md) lists what apps rely on from a release, which sets what counts as a breaking change ([#31](https://github.com/ErikBean/factory/pull/31)).

## 0.3.1

### Patch Changes

- b0f9112: Releases are now made from change notes: each pull request adds one in `.changeset/`, CI requires it, and `npx changeset version` writes the version and `cdk/CHANGELOG.md`, where versions after 0.3.0 are recorded. Before 1.0, a minor version means apps must act, and a patch is everything else. The template's skills check now compares an app's pin with the factory's latest release rather than its `main` branch, so unreleased skill changes no longer show as "behind". ([#22](https://github.com/ErikBean/factory/pull/22))
- b0f9112: `release.sh` no longer takes a missing tag for one at another commit ([#20](https://github.com/ErikBean/factory/pull/20)), and offers to retry the npm approval while npm's automated review is still running, instead of exiting ([#21](https://github.com/ErikBean/factory/pull/21)).
- 5dace95: The `factory-reviewer` skill reports changes to an app's factory pins: a pin to a branch or commit is blocking, and a move to a release is noted. `factory-repo-setup` checks that the agent can't assume the `ci` bootstrap's roles, asks the human to confirm the management account, names the identity for the admin step, and says to ask AWS early to verify the account for CloudFront. ([#27](https://github.com/ErikBean/factory/pull/27))
- b0f9112: The template's skill scripts, CI comment and spec source name refer to the factory, not factory-skills and aws-agent-bootstrap ([#21](https://github.com/ErikBean/factory/pull/21)).

## 0.3.0 and earlier

See [CHANGELOG.md](../CHANGELOG.md) at the repository root.
