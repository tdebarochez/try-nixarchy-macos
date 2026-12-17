@AGENTS.md

# This fork

This repository is `try-nixarchy-macos`, a fork of [omacom/try-omarchy](https://github.com/omacom/try-omarchy) that launches Nixarchy instead of Omarchy. The `upstream` remote points at omacom. Nothing goes back upstream: follow its conventions so merges stay easy, not to send PRs there.

- **Keep the fork's own files apart.** Prefer new files to edits of upstream files, so upstream merges don't conflict. The harness lives in `.claude/`, `.github/scripts/`, `.github/ISSUE_TEMPLATE/task.yml`, `.github/workflows/{issue,harness}.yml`, `tests/harness.test.sh`, the `try-nixarchy-macos` plugin (`.claude-plugin/`, `plugins/`) and this file. Upstream's `.github/workflows/ci.yml` carries three fork edits to keep on every sync. The first is the `changes` and `tests` jobs, `needs: changes` with its `if:` under each job's `name:`, and a concurrency group per commit on push. Together they skip the jobs when `.github/scripts/ci-changes.sh` finds only docs or tooling changed, and still report the checks `main`'s ruleset requires. The second is the `speed` job at the end, which checks each job's time against `.github/ci-budgets`: a new upstream job needs a line there. The third, also in `guest-desktop.yml`, is the versions of GitHub's own actions, which run on Node.js 24: never take an older one from upstream.
- **Write the fork's docs in `docs/nixarchy/`:** Nixarchy, the image, and how this fork differs from upstream. The rest of `docs/` stays as upstream wrote it, even where it says Try Omarchy, so merges resolve cleanly.
- **Sync with upstream** with [agents/skills/sync-upstream.md](agents/skills/sync-upstream.md).

# Workflow

Never switch branches, pull, stash, reset or clean up in the main checkout, and leave other worktrees and branches alone.

Every new task runs in its own worktree: call EnterWorktree with a short task name before the first edit. A hook refuses edits, and git commands that change the checkout, in the main checkout.

When the task is done, stop and ask the user to type `/try-nixarchy-macos:ship`: it commits, reviews the branch with `/code-review` and fixes what it confirms, pushes to `origin` and opens the PR against `main` of this fork. `/ship` alone refuses to open a PR on a fork, and only reviews here: it does not watch a PR while this repository's hooks check Bash commands. The user follows CI and merges. Claude cannot start either command itself. Once the PR is merged, ExitWorktree with `remove`.

Commit subjects and PR titles follow upstream: they say what changes for the user, for example `Keep audio playing after the Mac sleeps`.

# GitHub issues

Issues go to this fork, never to omacom.

Write task issues in English, with a title that says what changes for the user, the `task` label, and these sections in this order. Keep every section, even if it holds one line; write "None" rather than drop one. Write the body to a file and pass it with `gh issue create --repo tdebarochez/try-nixarchy-macos --label task --body-file <literal path>`.

Three things enforce it, all on `.github/scripts/check-issue.sh`: a hook refuses `gh issue create`/`edit` with a body that fails it or that does not come from a file, and `gh issue create` without `--repo` or on omacom; the `issue` workflow labels a `task` issue that fails it `needs-template` and comments what is wrong; and on github.com the `Task` form has the same sections. Bug reports and change proposals from people keep upstream's templates and are not checked.

```markdown
## Intent
What should change and why, in two or three sentences, from the user's point of view.

## Success criteria
- [ ] Observable outcomes that say the issue is done, each one checkable.

## Out of scope
- What this issue deliberately leaves out, and where it goes instead if known.

## Implementation plan
1. Files and steps, in order.

## Test plan
- Commands or cases that prove each success criterion: `make test`, `make e2e`, CI.

## Context
Links (issues, PRs, commits, upstream), measurements, and constraints found so far.
```
