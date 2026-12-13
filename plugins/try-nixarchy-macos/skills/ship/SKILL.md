---
name: ship
description: Commit the worktree, review the branch, push it to origin and open its pull request on the fork. Only when the user runs it.
disable-model-invocation: true
allowed-tools: Skill(code-review) Edit Bash(git status *) Bash(git add *) Bash(git commit *) Bash(git push -u origin *) Bash(gh pr view --repo tdebarochez/try-nixarchy-macos *) Bash(gh pr create --repo tdebarochez/try-nixarchy-macos *)
---

# Ship to the fork

`/ship` refuses to open a pull request on a fork, because it cannot tell which repository it belongs to. It also refuses to watch one here, because this repository's hooks check Bash commands; it only reviews. This skill reviews the branch with the `code-review` skill, opens the pull request on `tdebarochez/try-nixarchy-macos`, never on omacom, and leaves the merge to the user.

1. **Check where you are.** Stop and tell the user if the session is in the main checkout, or if the branch is `main`. Run every step from the worktree root. Done when you are on a task branch in its worktree.
2. **Commit.** If `git status --short` shows changes, stage them and commit. The subject says what changes for the user, like upstream's (`Keep audio playing after the Mac sleeps`). Add the attribution trailer your instructions ask for. Never commit secrets or personal data. Done when `git status --short` prints nothing.
3. **Review.** Run the `code-review` skill with the arguments `medium <branch>`, so it reviews every commit the branch adds over `main`. Check each finding against the code. Fix each finding you confirm, then commit the fixes as in step 2, with a subject such as `Fix what the review found`. Keep a list of every finding with its outcome: fixed, or left with the reason. Done when every finding has an outcome and `git status --short` prints nothing.
4. **Push.** `git push -u origin HEAD`. Never push to `upstream`. Done when the push succeeds.
5. **Open the pull request**, unless `gh pr view --repo tdebarochez/try-nixarchy-macos <branch>` already finds one. Write the body to a file following `.github/pull_request_template.md`: what and why, the exact commands run and their results, what was not checked, and a `Review` section with the list from step 3, or "No findings". Then run `gh pr create --repo tdebarochez/try-nixarchy-macos --base main --head <branch> --title "<subject>" --body-file <literal path>`. Done when the pull request has a URL.
6. **Hand over.** Give the user the pull request's URL, the review outcome from step 3, and the command to follow its CI: `gh pr checks <number> --repo tdebarochez/try-nixarchy-macos --watch`. The user merges it; never merge it yourself. Done when the user has all three.
