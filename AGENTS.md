# Heartwood

Code shared by Oak Compendium (`~/dev/oaks`) and Gallformers (`~/dev/gallformers`). What's here is used by both, so it must fit both: anything specific to one app (its modules, paths, tokens, names or rules) stays in that app, and reaches heartwood only as a setting or an argument. Test fixtures (in `test/support/`, and the preview's in `ui/dev.exs` and `ui/dev/`) may come from one app, and say whose they are.

## Where things are

- **`guardrails/`** (`heartwood_guardrails`): `bin/` has the scripts (the review packet and recorders, the CI classifier, `check-toolchain`, `stop-dev-server`); `hooks/` the commit gate, the push guard and their installer; `review/` the reviewers' instructions; `lib/` the checks (ratchets, retirements, copied code, the architecture review) and the `mix heartwood.*` tasks; `actions/` the GitHub action.
- **`ui/`** (`heartwood_ui`): `lib/heartwood/ui/` has the components, each with its hook and CSS; `dev.exs` and `dev/` the preview; `test/browser/` the Playwright tests.
- **`dev/`** is heartwood's own use of `guardrails/`, as an app has it: settings, checklists and hook shims. **`docs/`** has the architecture docs, the backlog and the plans (`docs/plans/`: one per piece of planned work, holding its scope and decisions, deleted when the work ships).
- **An app** depends on each package from GitHub by tag, in its `mix.exs`, so `guardrails/` is at `deps/heartwood_guardrails/guardrails` there. Its settings are in its `dev/guardrails/config.sh`, and `HEARTWOOD_PATH` points it at a local checkout instead.

## Working here

- **Run everything inside the Nix dev shell** (direnv, or `nix develop -c <cmd>`): the same Elixir and OTP as both apps.
- **Each package is its own Mix project** in its folder (`guardrails/`, `ui/`); run mix there.
- **`make done-checks` must pass** before work is finished: each package's `mix precommit` (format, compile with warnings as errors, `credo --strict`, unused deps, tests), Dialyzer and the security audits, and `heartwood_ui`'s browser tests. CI requires the same.
- **For definitions, references and callers, use your language-server tool (Expert) rather than grep.** Name a file in the package you're asking about: Expert starts for the Mix project a file is in, and a search from the root without one finds no server. It doesn't see a component's `<.name>` tags in HEEx templates, so grep for those.
- **Search before you write.** Look in the packages for code that already does the job before adding a module, function or script.
- **Components are tried and tested in a real browser**: `heartwood_ui`'s preview (`mix dev` in `ui/`) shows each one in every state and in both apps' themes, and its Playwright tests run against it. Node and npm are for those tests only; the apps never need them.
- **Scripts and hooks are tested** by running them for real (git in throwaway repositories, `check-toolchain` against fixture roots). A change to one changes its test.
- **Prose isn't hard-wrapped:** one line per paragraph or list item, in docs, READMEs, changelogs and commit message bodies. Code comments follow the file.

## Before you commit

The pre-commit hook (`dev/githooks/`, installed by `make hooks`) blocks a commit without a passing reuse review. A commit touching only prose needs none: Markdown, AGENTS.md and CLAUDE.md included, and `LICENSE` (`HEARTWOOD_PROSE` in `dev/guardrails/config.sh`), except the reviewers' instructions in `guardrails/review/`.

1. Stage files by name, then run `guardrails/bin/review-packet`.
2. A reviewer with fresh context, not yours, follows the packet and records its verdict.
3. On block: fix, restage, review again. Never re-run the review for a different answer; disputes go to Jeff.
4. Commit once it passes.

Never force-push, and never push main; the pre-push hook blocks both. Changes reach main through pull requests, which Jeff merges.

## Changes and releases

- **The contract** is what each package's README lists under "Contract". A change to it gets an entry in that package's CHANGELOG.md, under "Unreleased", with "Upgrade:" steps when an app has to do something.
- **Versions** are tags, `v0.y.z`, one series for both packages. While it's 0.x, a change that needs action from an app is a minor version; a drop-in is a patch. A package's `@version` in `mix.exs` matches the tag that releases it.
- **A release** rides in the PR whose change it releases: that PR's last commit turns the changelog's "Unreleased" into the version and date. After Jeff merges it, the agent drafts a GitHub release of the tag on the merge commit, with the package's changelog entry as its notes (`gh release create vX.Y.Z --draft --target <merge commit> --title vX.Y.Z --notes-file <entry>`), and gives Jeff its link. Publishing the draft is his go-ahead: it creates the tag, which only he can do (the `tags` ruleset). No separate release PR.
- **A change is done** when it's tagged with its changelog entry, the app that needed it is on the new tag with its checks passing, and the other app either is too or has an entry in its `docs/backlog.md` ("Upgrade heartwood to vX.Y.Z: <steps>").
- **A bug found in an app** is fixed here, with the app pointed at this checkout (`HEARTWOOD_PATH=~/dev/heartwood`), never in the app's `deps/`.
