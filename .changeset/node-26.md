---
"@favabean/factory-cdk": minor
---

The factory and its apps move to Node.js 26, the active LTS, from 24, which is now in maintenance ([#49](https://github.com/ErikBean/factory/issues/49)). The types and the runtime move together, so code can't type-check against APIs the runtime lacks:

- The factory's own `.nvmrc` and the template's are `26`. The reusable workflows (`app-ci`, `app-deploy`, `app-dev-cleanup`, `app-prod-diff`) read the app's `.nvmrc`, so an app's CI and deploys run on 26 once it changes its own.
- `@types/node` is `^26` in the library and the template.
- `FunctionUrlSite`'s function runs on Lambda's `nodejs26.x` runtime instead of `nodejs24.x`.
- The template's Dependabot ignores major updates to `@types/node`, as it does minor and major updates to `aws-cdk-lib`, so it doesn't propose types ahead of the runtime. A factory release moves the major.
- `platform/client/machine.env.example` installs Node.js 26 (`NODE_MAJOR=26`). On an existing machine, set it in `config.local/machine.env` and re-run `platform/client/setup-dev-machine.sh tools`.

**Upgrading:** set `.nvmrc` to `26`, set `@types/node` to `^26` in `package.json` and run `npm install` for the lockfile, and add the `@types/node` major-update ignore to `.github/dependabot.yml` from the template. An app with a `FunctionUrlSite` gets the `nodejs26.x` Lambda runtime on its next deploy, with no code change; check `dev` after deploying.
