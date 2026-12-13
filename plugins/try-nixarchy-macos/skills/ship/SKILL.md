---
name: ship
description: Commit the worktree, push its branch to origin and open its pull request on the fork. Only when the user runs it.
disable-model-invocation: true
allowed-tools: Bash(git status *) Bash(git add *) Bash(git commit *) Bash(git push -u origin *) Bash(gh pr view --repo tdebarochez/try-nixarchy-macos *) Bash(gh pr create --repo tdebarochez/try-nixarchy-macos *)
---

# Ship to the fork

`/ship` refuses to open a pull request on a fork, because it cannot tell which repository it belongs to. It also refuses to watch one here, because this repository's hooks check Bash commands; it only reviews. This skill opens the pull request on `tdebarochez/try-nixarchy-macos`, never on omacom, and leaves the merge to the user.

1. **Check where you are.** Stop and tell the user if the session is in the main checkout, or if the branch is `main`. Run every step from the worktree root.
2. **Commit.** If `git status --short` shows changes, stage them and commit. The subject says what changes for the user, like upstream's (`Keep audio playing after the Mac sleeps`). Add the attribution trailer your instructions ask for. Never commit secrets or personal data.
3. **Push.** `git push -u origin HEAD`. Never push to `upstream`.
4. **Open the pull request**, unless `gh pr view --repo tdebarochez/try-nixarchy-macos <branch>` already finds one. Write the body to a file following `.github/pull_request_template.md`: what and why, the exact commands run and their results, and what was not checked. Then run `gh pr create --repo tdebarochez/try-nixarchy-macos --base main --head <branch> --title "<subject>" --body-file <literal path>`.
5. **Hand over.** Give the user the pull request's URL and the command to follow its CI: `gh pr checks <number> --repo tdebarochez/try-nixarchy-macos --watch`. The user merges it; never merge it yourself. Mention that `/ship` gives a review of the branch if they want one.
