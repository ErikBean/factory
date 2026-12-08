# Factory config

The orchestrator reads `factory.config.yaml` at the root of the project being built, then `factory.config.local.yaml` if it exists, and merges the second over the first. Keep the local file out of git. It is for settings that mustn't be published, such as paths to private notes. Every key is optional. Missing keys take the defaults below, and with no file at all the factory runs on the defaults. [../templates/factory.config.yaml](../templates/factory.config.yaml) is a copy to start from.

## Defaults

```yaml
workflow:
  spec: openspec        # openspec | none
  tests: red-green      # red-green | tests-with-code | none

tdd:
  batch: group          # group | task | change
  suite_budget: 120     # seconds the full test command may take; 0 means no budget

confirm:
  before_build: true    # show the flow and wait for a yes before any stage runs
  after_spec: true      # human reviews the OpenSpec change before tests are written
  before_ship: true     # human approves the commit, archive and push

commands:
  test: ""              # detected from the project when empty
  lint: ""              # run by green and ship when set
  typecheck: ""         # run by green and ship when set
  deploy_dev: ""        # deploys the branch's dev stage; green runs it when set
  smoke_dev: ""         # smoke-tests the deployed dev stage
  destroy_dev: ""       # destroys the branch's dev stage by hand; CI does it when a PR closes

dev:
  profile: ""           # AWS CLI profile the dev commands run with

research: []           # knowledge bundles the spec stage proposes requirements from; see below

agents: {}              # model and effort for each stage's sub agents; see below

review:
  max_rounds: 2         # review → fix loops before the human is asked
  verify: true          # verifiers check blocking and should-fix findings before anyone acts on them
  requirements: []      # outside sources the change must agree with; see below
  checks: []            # extra commands whose output the reviewer uses as evidence

ship:
  mode: pr              # pr | commit | none
  branch_prefix: factory/
  archive: true         # run `openspec archive` as part of ship
  review_queue: 3       # most factory pull requests open at once; 0 means no limit
```

## Keys

### `workflow.spec`

- `openspec`: the spec stage writes an OpenSpec change, and later stages work from its scenarios and tasks.
- `none`: no spec stage. The orchestrator writes acceptance criteria in the chat and gets the human's approval. They stand in for scenarios.

### `workflow.tests`

- `red-green`: a red stage writes failing tests before each green stage.
- `tests-with-code`: no red stage. The implementer writes the tests along with the code.
- `none`: no tests are written. The reviewer flags this as a risk on every run.

### `tdd.batch`

The size of each red-green cycle:

- `group`: one cycle per numbered group in `tasks.md`.
- `task`: one cycle per checkbox. This is the closest to classic TDD, but it spawns the most agents.
- `change`: one cycle for the whole change.

### `tdd.suite_budget`

The most seconds the full test command may take at a red or green gate. Past it, or when the time more than doubles between gates, the orchestrator stops before the next batch and asks the human. The default, 120, is a common limit on how long an agent's command may run: a suite past it can't be run by the stages. `0` leaves only the doubling check.

### `confirm.*`

These are the human checkpoints. Turning `before_build` off lets the factory start without asking, but it still prints the flow it's using. Leave `before_ship` on unless the run can't reach anything shared, because ship can push and open a PR.

### `commands.deploy_dev`, `commands.smoke_dev`, `commands.destroy_dev` and `dev.profile`

For an app with a `dev` stage in a sandbox account, such as one `factory-repo-setup` set up. When `deploy_dev` is set, green ends by deploying the branch's `dev` stage and running `smoke_dev` against it, and review checks the result. The `dev` stage stays up while the pull request is open, and the repo's CI destroys it when the pull request merges or closes. `destroy_dev` is for removing it by hand, such as when ship didn't open a pull request.

The commands run with `AWS_PROFILE` set to `dev.profile`, which must be a profile for the agent account, never an admin profile or one for production. `deploy_dev` needs `dev.profile`; with `deploy_dev` set and no profile, green stops with `needs-human`.

### `research`

Research the spec stage reads before it writes the change, so the requirements it proposes start from evidence rather than from the request alone. Each entry is a project's folder in a knowledge bundle in [OKF](https://github.com/GoogleCloudPlatform/knowledge-catalog/blob/main/okf/SPEC.md) form: an `index.md` listing its concepts, with `findings/`, `questions/` and, in older bundles, `decisions/`.

The research informs; it doesn't decide. The human decides in the spec review (`confirm.after_spec`), where the orchestrator lists every requirement the spec stage took from the research. So:

- A project **Question**'s recommendation is a proposal the spec stage may turn into a requirement, citing the Question.
- A **Decision** file is a legacy record of an earlier choice. Treat it as a strong recommendation, cited the same way.
- A **Finding** is evidence. It can support a requirement's numbers or wording, but never becomes a requirement by itself.
- Where the research offers options with no recommendation, or recommends something the request contradicts, the spec stage stops with `needs-human` and puts both in Questions.

Each entry has:

- `name`: how the spec and review refer to it.
- `path` and/or `url`: the project's folder on disk, read first if present, and its URL, used for citations. With only a `path`, citations name the file.
- `private`: `true` if it must not be quoted, linked or named in the repo or a pull request. Requirements then give their reasoning in plain words. Put private entries in `factory.config.local.yaml`. A private app repo can cite a private research repo by URL, so it needn't mark it private.

```yaml
research:
  - name: my-app research
    path: ~/Code/research/knowledge/projects/my-app
    url: https://github.com/example/research/tree/main/knowledge/projects/my-app
```

The reviewer reads the same entries, and reports code that contradicts a recommendation the spec cited as a `should-fix`.

### `agents`

How each stage's sub agents run. List only the stages you want to change. With no `agents` key, every stage runs on the runtime's defaults.

The keys are the stages, `spec`, `red`, `green`, `review`, `verify` and `ship`, plus `observe` for the observer's notes during the run, `retro` for its retro and write, and `default` for every stage that doesn't set its own. Each value is either a model name, or a map with any of:

- `model`: a name the runtime's sub agent tool accepts, such as `opus`, `sonnet` or `haiku` in Claude Code.
- `effort`: how hard the agent works within its model, such as `low`, `medium`, `high`, `xhigh` or `max` in Claude Code.

Each setting is resolved on its own: the stage's entry, then `default`, then the runtime's default, usually the conversation's own model and effort. The orchestrator itself runs on the conversation's settings, which this file can't change.

Every stage agent re-reads its prompt and the files it opens on every turn, so its model and effort are most of what a stage costs. Keep the strongest settings where judgment decides the outcome, and try cheaper ones where a gate checks the work:

```yaml
agents:
  default: { effort: medium }
  spec: opus                            # proposes the requirements the human decides on, once per change
  review: { model: opus, effort: high } # finding what's wrong is the whole job
  verify: sonnet                        # checks the reviewer, so not much weaker than it
  red: haiku                            # the orchestrator runs the tests after each red and green,
  green: haiku                          # and green can't change red's tests
  ship: { model: haiku, effort: low }   # mechanical
  observe: haiku                        # appends notes
  retro: sonnet                         # turns the notes into findings
```

A cheaper call that has to be retried isn't cheaper. If a stage's handoffs keep failing their gate on the settings here, the orchestrator offers the human a stronger model or more effort for the rest of the run. The observer records each stage's model and effort, so runs on different settings can be compared.

Which tools a stage gets isn't a setting here. It comes with the stage's role, and where the runtime supports it, the factory ships an agent definition per stage with just those tools, such as Claude Code's in [claude-code.md](claude-code.md). If a repo ever needs to change a stage's tools, that setting would sit beside `model` and `effort` in the stage's entry.

### `review.verify`

With `verify` on, the orchestrator spawns verifiers that try to refute each finding before it goes to the implementer or the human. Each blocking finding gets three verifiers and survives on two confirmations. Each should-fix finding gets one. Nits aren't verified. Severity can be lowered by verification but never raised. Turn it off for a quick run where review cost matters more than false findings.

### `review.requirements`

Sources outside the change's own OpenSpec change that it must agree with, such as specs in another repo, recorded decisions, or the templates the repo was set up from. The reviewer reads each one and reports where the change contradicts it. When sources disagree, findings list them all, ranked: the change's own spec and `spec` sources, then `decision`, then `template`, then general practice.

Each entry has:

- `name`: how findings refer to it.
- `kind`: `spec`, `decision` or `template`.
- `path` or `url`: a file or folder on disk, or a page the reviewer can fetch. In a `url`, `{pinned}` stands for the factory commit the skills were synced from, in `.agents/factory-skills.json`.
- `private`: `true` if it must not be quoted, linked or named in the repo or a pull request. Findings then state what it requires as a plain requirement. Put private entries in `factory.config.local.yaml`, so their paths aren't published either.

```yaml
review:
  requirements:
    - name: account specs
      kind: spec
      url: https://github.com/example/account-setup/tree/main/openspec/specs
    - name: repo setup templates
      kind: template
      url: https://github.com/example/factory/tree/{pinned}/skills/factory-repo-setup/templates
```

### `review.checks`

Commands the reviewer runs in addition to the tests, lint and typecheck, whose output it treats as evidence, such as a workflow scanner. A check's warning becomes a finding only when the reviewer can say what it breaks. The commands must be installed where the factory runs.

```yaml
review:
  checks:
    - zizmor --offline .github/workflows
```

### `ship.mode`

- `pr`: commit, push the branch and open a pull request.
- `commit`: commit to the branch and don't push.
- `none`: leave the changes uncommitted for the human.

### `ship.review_queue`

The most factory pull requests that may be open at once, counted by `ship.branch_prefix`. With that many open, the orchestrator doesn't start a build, and tells the human which pull requests are waiting for their review. The binding constraint on a factory is how many decisions wait on the human, not how many agents can run. `0` turns the limit off. It applies only with `ship.mode` `pr`.

## Examples

A quick local run with no checkpoints between stages:

```yaml
confirm:
  after_spec: false
ship:
  mode: commit
```

A project that doesn't use OpenSpec:

```yaml
workflow:
  spec: none
```
