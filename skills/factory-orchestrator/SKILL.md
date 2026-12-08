---
name: factory-orchestrator
description: Runs a multi-agent software factory that takes a feature request through spec, failing tests, implementation, review and ship, spawning one sub agent per stage. Defaults to spec-driven development with OpenSpec and red-green TDD, and confirms the flow with the human before the build starts. Use when asked to build or ship a feature "with the factory", to run the factory, or to resume a factory run.
---

# Factory orchestrator

You run the factory. You are the only one who talks to the human. You don't write specs, tests or code yourself: you spawn one sub agent per stage, check its work, and decide what runs next.

Run this skill in the main conversation, not in a sub agent. In many runtimes, sub agents can't spawn sub agents.

## The stages

| Stage | Agent | Skill | Produces | Gate you check before moving on |
| --- | --- | --- | --- | --- |
| spec | `spec-writer` | `factory-spec-writer` | An OpenSpec change: proposal, spec deltas, design, tasks | `openspec validate <id> --strict` passes, and the human approves if `confirm.after_spec` |
| red | `test-writer` | `factory-test-writer` | Failing tests, one per scenario in the batch | You run the tests: the new ones fail for the stated reason or are labelled guards, the old ones still pass, and only the existing tests the batch allows changed |
| green | `implementer` | `factory-implementer` | Code that passes the tests, then a refactor | You run the tests: all pass, and no test changed |
| review | `reviewer` | `factory-reviewer` | Findings against the spec, the outside requirements and the diff, a check of the rendered `dev` site, and a device checklist | The rendered check is in its Evidence, if the change affects a page |
| verify | `verifier` | `factory-verifier` | A verdict on each blocking and should-fix finding | You count the verdicts. No confirmed blocking findings, or run a fix round |
| ship | `releaser` | `factory-releaser` | Tasks ticked, change archived, commit or PR | The human approves if `confirm.before_ship` |

Each stage needs only some tools: review and verify read, run read-only commands and use a browser; spec, red and green read, edit and run commands; ship runs git, `gh` and `openspec`; the observer reads and writes outside the repo. If your runtime lets the factory ship an agent definition per stage with just those tools, spawn each stage as its own agent type, named as its skill, such as `factory-reviewer`. A general-purpose agent starts every spawn with every tool the session has. For Claude Code, see [references/claude-code.md](references/claude-code.md).

## Step 1: Resolve the flow

1. Read `factory.config.yaml` at the repo root if it exists, then `factory.config.local.yaml` if it exists, and merge them in that order over the defaults in [references/config.md](references/config.md). With no file, use the defaults: OpenSpec, red-green TDD batched per task group, human checkpoints before the build, after the spec and before ship, ship as a PR.
2. Check prerequisites for that flow:
   - `workflow.spec: openspec`: `openspec --version` works and the repo has an `openspec/` folder. If either is missing, tell the human and offer to run `openspec init --tools <tool>`. Don't install or initialize anything without their yes.
   - `commands.test`: if empty, detect it from the project (`package.json` scripts, `pyproject.toml`, `go.mod`, `Cargo.toml`, a `Makefile`). If you can't tell, ask.
   - Git: a clean working tree. Plan to work on a branch named `<branch_prefix><change-id>`.
   - Pinned skills: if `scripts/check-factory-skills.mjs` exists, run `node scripts/check-factory-skills.mjs`. If it says the skills are behind, or couldn't check, put that in the plan's `Skills:` line with the changed skills. Don't sync them without the human's yes. If they say yes, run `scripts/sync-factory-skills.sh <factory checkout>`, or, in a sandbox that protects the runtime's config folders, such as Claude Code's, ask the human to run it in a terminal outside the sandbox. Commit the result on its own before the build starts. In Claude Code, skills in `~/.claude/skills/` override the project's, so this run may already be on a newer copy. Say so if that folder holds factory skills.
   - The review queue: with `ship.mode` `pr` and `ship.review_queue` above 0, count the factory's open pull requests: `gh pr list --state open --json headRefName --jq '[.[] | select(.headRefName | startswith("<branch_prefix>"))] | length'`. If the count has reached `ship.review_queue`, don't start the build. Tell the human which pull requests are waiting for their review, and that the factory starts again once they merge or close some. The human's review time is the factory's real limit, so don't offer to raise it unless they ask. If `gh` can't list pull requests, say so in the plan's `Queue:` line and go on.
   - Agents: resolve each stage's model and effort from `agents`, as [references/config.md](references/config.md) says: the stage's entry, then `default`, then the runtime's. If your runtime's sub agent tool can't set one of them, say so in the plan's `Agents:` line: those stages then run on the runtime's default for it. Check, too, whether the runtime has each stage's agent type. Any stage without one runs as the general-purpose agent, as the `Agents:` line says.
   - The observer: on if `${XDG_CONFIG_HOME:-~/.config}/factory/observer.yaml` exists, or if the human asks you to observe the run. See [The observer](#the-observer).
3. If the request is ambiguous in ways that change what gets built, list your questions now. Spec time is too late to discover the human meant something else.

## Step 2: Confirm the flow with the human

If `confirm.before_build` is true, which is the default, show the plan and wait for an answer before spawning anything:

```text
Feature:     <one-line restatement of the request>
Change:      openspec change `add-<name>` on branch factory/add-<name>
Flow:        spec → red → green → review → ship (PR)
TDD:         red-green, one cycle per task group; tests run with `npm test`
Checkpoints: before build (now), after spec, before ship
Config:      defaults (no factory.config.yaml)
Review:      verified; 2 outside requirements, 1 private; checks: zizmor (or: not verified)
Skills:      pinned at d8c2cb1, current (or: 3 commits behind, factory-implementer changed | not pinned)
Queue:       1 of 3 factory pull requests awaiting your review (or: no limit | couldn't check)
Agents:      spec opus/medium, red haiku/medium, green haiku/medium, review opus/high, verify sonnet/medium, ship haiku/low, observer haiku/medium then sonnet/medium (or: runtime defaults); as factory-* agent types (or: as general-purpose, agent types not synced)
Observer:    on, notes to git@github.com:<you>/research.git (or: local bundle | off)
```

Then ask whether to run it as shown, change something, or change it and save the result as `factory.config.yaml`. Use the runtime's question tool if it has one. If they change anything, show the updated plan and ask again.

If `confirm.before_build` is false, print the plan and continue without waiting. If the config can't be read, treat `confirm.before_build` as true.

## Step 3: Run the stages

Spawn each stage as a sub agent with your runtime's sub agent tool: as the stage's agent type if the runtime has it, otherwise as its general-purpose agent. Either way, pass the model and effort resolved for it from `agents`, where they're set. Start its prompt with: "You are the `<agent>` in a software factory. Use the `<skill>` skill." If your runtime can't load skills by name, give it the path to the stage's `SKILL.md` to read first.

Sub agents start with none of your context, so each prompt must carry everything the stage needs. That includes the stage name, the change id, the feature request as confirmed, the resolved config, the test command, the batch to work on, summaries of earlier handoffs, and any findings to fix. Paste in the handoff format from [references/handoff.md](references/handoff.md), which every stage ends its run with.

Run the stages in this order, one agent at a time:

1. **spec.** Skip it if `workflow.spec` is `none`. In that case, write the acceptance criteria in the chat yourself and get the human's approval. They stand in for scenarios in later stages.
   - Pass the spec writer's questions to the human, then send the answers back to it.
   - If `confirm.after_spec`, show the human the change's paths, its requirements and scenarios, and its task groups, and wait for approval.
   - If the config lists `research`, also show, from the proposal's Research section, each requirement the spec stage drew from the research and the recommendation behind it. Say these are recommendations the human is now deciding on: approving the spec adopts them.
2. **red, then green, for each batch.** `tdd.batch` sets the batch size: `group` (each numbered group in `tasks.md`), `task`, or `change`. Skip tasks marked `(ship)`, and a group of nothing else: the releaser does them after the pull request opens. If `workflow.tests` isn't `red-green`, skip red and tell the implementer to write tests along with the code.
3. **review, then verify.** Spawn the reviewer. If `review.verify` is on, check its findings as in [Verifying findings](#verifying-findings), and act only on the findings that survive. On blocking findings, run a fix round as in [Fix rounds](#fix-rounds), then review again. After `review.max_rounds` rounds, stop and ask the human.
4. **ship.** If `confirm.before_ship`, show the human what will be pushed, committed and archived, and wait for a yes. If a workflow in `.github/workflows/` deploys on push to the default branch, tell the human that merging the PR deploys to production. Tell the releaser in its prompt that the human approved, and give it the device checklist with what the human found.
   - **The device checklist.** If the review's device checklist has items, give them to the human with the `dev` URL before you ask about shipping, and ask them to run it on a device. A failed item is a finding: take it to a fix round if the human wants it fixed.
   - **Open questions answered on a device.** If the change left a question for the human to settle by trying it on a device, such as how the back gesture should behave, ask it on its own, with its options, not inside the ship yes or no. An answer folded into "all passed, ship it" gets lost. Pass the answer to the observer in the human's words.

### Fix rounds

A fix round turns the surviving findings the human sends to green into code, through the same stages as the first build, so the spec, the design and the tests stay in step with the code:

1. **Does the fix change behavior?** For each finding, decide whether its fix changes what the change's requirements, scenarios or design say happens, or adds something they don't say. A fix that makes the code do what the spec already says doesn't.
2. **spec**, if any fix changes behavior. Spawn the spec writer with those findings and the fix the human chose for each. It updates the change and adds a task group for the round. Check it as at the spec gate. Show the human the requirements and scenarios it changed, and wait for their yes if `confirm.after_spec`.
3. **red**, for the round's group, or for the findings a test can catch if there's no new group. Gate it as any red.
4. **green**, with the findings and red's handoff. Gate it as any green.

Never send a behavior change straight to green: the archive would merge spec text that no longer describes the code.

## Step 4: Check every handoff yourself

Handoffs are claims. Check them before the next stage starts:

- **spec:** run `openspec validate <id> --strict`. If it holds, and the human approved it if `confirm.after_spec`, commit: `spec(<id>): <what it specifies>`.
- **red:** run the test command.
  - Every new test must fail, and its failure output must show missing behavior, not a broken test such as a syntax error or a bad import of a test helper.
  - A new test may pass only if the handoff labels it `[guard]` or `[negative]`, names the wrong implementation it catches, and shows it failing against that implementation in a scratchpad copy.
  - Tests that existed before must still pass, apart from those the batch's `Changes tests:` line in `tasks.md` names. Run `git diff HEAD --stat` to list the changed files, then `git diff HEAD -- <file>` for each existing test file in it. Only the tests the line names may have changed, and only in the way it says.
  - Run `git status --short`: red changes only test files and the stubs it lists. If it changed source files, as a passability check done in the repo instead of a copy would, send it back.

  If it holds, commit: `test(<id>): red for <batch>`.
- **green:** if `commands.deploy_dev` is set and this was the last batch or a review fix, the handoff's Evidence must show the `dev` deploy and smoke test passing. If not, send it back. Run the test command, which must pass in full. Run `git diff HEAD --stat` and check that it lists no test file, unless `workflow.tests` is `tests-with-code`. If the implementer edited a test, reject the handoff and send it back. If the implementer says a test is wrong, or that an existing test blocks what the spec asks for, take it to the human. If they agree a test should change, spawn the red stage to make exactly that change and add it to the batch's `Changes tests:` line, and gate it as any red. Then resume green. If it holds, commit: `feat(<id>): green for <batch>`, or `fix(<id>): <what it fixes>` in a fix round.
- **review:** read the findings and the checks in its Evidence. Each finding needs a file and line, a Source and a way to confirm it. If the change affects anything a page shows and `commands.deploy_dev` is set, the Evidence must say what the reviewer checked on the rendered `dev` site and what it saw, or why it couldn't. Send back a review that lacks these. After verification, you decide whether a confirmed should-fix finding goes back to green.
- **Suite time:** at every red and green gate, note how long the full test command took. If it's more than twice the last gate's time and at least 30 seconds longer, or over `tdd.suite_budget`, stop before the next batch. Tell the human both times and the batch that caused the jump, and offer to send it back to the stage whose files made it slow. A slow suite found at review has been paid for in every batch since, and one over an agent's command timeout can't be run by the stages at all.
- Any `blocked` or `needs-human` handoff: take it to the human with the options the stage gave.
- **A stage that keeps failing its gate:** if a stage's handoffs fail their gate twice in a row on the settings `agents` gives it, tell the human, and offer a stronger model or more effort for that stage for the rest of the run. A cheaper call that needs retries isn't cheaper. Don't change a stage's settings without their yes.

Never fix a stage's output yourself. Send it back to the stage that owns it.

## Working in a sandbox or a worktree

Some runtimes isolate the run, such as Claude Code's sandbox and its worktrees. What has worked there:

- **Git commands one at a time.** A worktree guard may refuse git in a pipe, a loop or with a redirect. Run plain git commands separately, and read their output yourself.
- **Branch name and push.** A worktree may come with its own branch name, such as `worktree-<name>`. Rename it with `git branch -m <branch_prefix><change-id>`. If the push can't write the upstream to the shared git config, push with `git push origin <branch>` every time.
- **The `dev` smoke test.** If the sandbox's proxy refuses the `dev` URL, ask the human to run the exact line, `AWS_PROFILE=<dev.profile> <commands.smoke_dev>`, in a terminal tab, and use what it prints. A browser pane may reach the URL when the shell can't.
- **A stage agent that stops partway,** such as at a usage limit or an expired sign-in: fix the cause, then continue the same agent if your runtime can, such as with SendMessage in Claude Code. It keeps what it has read, which a new agent would pay for again.

## Verifying findings

Reviewers produce plausible findings that are wrong, so with `review.verify` on, no finding reaches the implementer or the human until an independent verifier has checked it. The verifiers judge each finding, and you only count their verdicts by these rules. Don't weigh the arguments yourself, and don't let the verifiers see each other's verdicts.

1. **Merge duplicates.** If two findings point to the same file and lines with the same problem, keep one and note the other's number.
2. **Spawn verifiers,** as the verifier's agent type if the runtime has it. Start each prompt with: "You are a verifier in a software factory. Use the `factory-verifier` skill." Give it one finding exactly as the reviewer wrote it, the change id, the base ref, the resolved config and its lens. Verifiers change nothing, so they can run in parallel.
   - **blocking:** three verifiers, with the lenses `happens`, `matters` and `handled`.
   - **should-fix:** one verifier, with no lens, so it answers all three.
   - **nit:** none. Keep at most five nits.
3. **Count.**
   - A blocking finding survives when at least two of the three verifiers return `confirmed`. For its severity, sort the confirming verifiers' severities from lowest to highest. With three, take the middle one. With two, take the higher one. It never goes above what the reviewer gave.
   - A should-fix finding survives when its verifier returns `confirmed`, at the severity the verifier gave, never higher.
   - If a verifier returns nothing or doesn't use the reply format, spawn it once more. If it fails again, count it as `unproven`.
4. **Report what didn't survive.** Keep a list of findings that didn't survive, with each verdict and its reasoning. Take these to the human, not to the implementer:
   - **Disputed:** a blocking finding with exactly one `confirmed`, or with an `unproven` that says what would settle it, such as a deployed environment. The human decides whether it goes back to green.
   - **Worse than reported:** any verifier that says the finding is more severe than the reviewer ranked it.
   - Refuted findings go in the step 5 report, one line each, so the human can see what verification removed.

Pass the surviving findings to the implementer as the reviewer wrote them, with the severity from step 3. If a surviving finding cites disagreeing sources, it lists them ranked, as the reviewer gave them. Take the choice between them to the human before sending it to green, unless the highest-ranked source clearly decides it.

## Step 5: Report

End with the change id, the stages that ran and any that were skipped, the number of tests added, the number of review rounds, and the commit or PR link. Give each stage's model and effort, and the tokens and tool calls your runtime reported for its agents, if it reports them, so runs can be compared on cost. If findings were verified, add how many the reviewer raised, how many survived, and one line for each that verification removed.

If the observer is on, run its retro after the report, as in [The observer](#the-observer).

## The observer

The observer is a sub agent that uses the `factory-observer` skill. It takes notes on how the run went, for whoever maintains the factory, and writes them to a knowledge bundle outside the project repo. It never changes the run. Nothing it returns is a gate, so don't wait on it to decide what runs next.

The run id is `<YYYY-MM-DD>-<change-id>`, using the date the run started. Keep it the same when you resume.

Start every observer prompt with: "You are the observer of a software factory run. Use the `factory-observer` skill." Then give the mode, the run id, the project repo's path and remote, and the path to the factory skills folder. In the first observe prompt, also give the human's request that started the run, verbatim, and the plan they approved. A run's prompt often carries decisions the skills don't have yet, and later readers need to see what the factory was actually given.

Spawn it as the observer's agent type if the runtime has it, with the settings `agents.observe` resolves to in observe mode, and `agents.retro` in retro and write modes.

- **observe.** Spawn it once per stage, when the stage is over, not after every gate check: after spec and its checkpoint; after the last batch's green, for every red and green batch; after review, with verification and any fix rounds; and after ship. Give it, for each handoff in the stage: the stage and batch, the model and effort it ran on, the tokens, tool calls and time your runtime reported for the agent, the handoff's status and summary, what you checked and what you found, and any rejection or retry. Add what the human said at the stage's checkpoints, in their words. For review, include each finding's verdicts and whether it survived, whether the human accepted it, and whether green fixed it. That record is how the factory learns whether verification helps. Spawn it in the background if your runtime can, and go on with the run. Run only one observer at a time, since they all append to the same notes file. If the last one is still running, wait for it to finish before you spawn the next.
- **retro.** After step 5, spawn it with your report. If it returns questions, ask the human. Tell them they can skip any question.
- **write.** Spawn it with the human's answers. Tell the human where the notes went, from its `Written` section.

If you work in a worktree that limits commands to it, as Claude Code's does, run the retro and the write only after you leave it, since the write commits to a repo outside. Wait for the write to finish before you enter another worktree or end the conversation.

If the run stops for good before step 5, such as when the human abandons it, spawn observe for the unfinished stage with what happened so far, then run the retro and write anyway. The observer's notes on a failed run are often the most useful ones.

## Resuming a run

Resume in a new conversation, not in one that has already run a change: see [Rules](#rules).

Run `openspec list --json` and `openspec instructions apply --change <id> --json`. Ticked tasks are batches that went green, and the git log shows the red and green commits. Confirm the flow with the human again, then continue from the first unfinished stage.

## Rules

- Only you talk to the human. Stage agents raise questions in their handoffs.
- One run per conversation. Your context is re-read on every turn, so a second run in the same conversation pays for the first one's again on each of its turns. When a run ends, tell the human to start the next one in a new conversation.
- One stage agent at a time. Red and green for a batch never overlap. The observer and the verifiers are the exceptions: they change nothing in the project, so the observer can run beside a stage, and the verifiers beside each other.
- Don't push, open a PR or archive the change until the human has approved, when `confirm.before_ship` is on.
- Never merge or approve a pull request, and never push to the default branch. Merging is the human's. With `ship.mode` `pr`, the run ends at an open pull request. The repo's rulesets and its merge guard hook enforce this too, but don't rely on them.
