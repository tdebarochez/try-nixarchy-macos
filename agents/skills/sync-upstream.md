# Sync with upstream

Bring omacom/try-omarchy's `main` into this fork.

1. Check the remote: `git remote get-url upstream` prints `https://github.com/omacom/try-omarchy.git`. If it is missing, add it with `git remote add upstream https://github.com/omacom/try-omarchy.git`.
2. In a new worktree, run `git fetch upstream` and `git merge upstream/main`. Merge, never rebase: the fork must keep upstream's commits as they are.
3. Resolve conflicts. Keep the fork's Nixarchy changes, and take upstream's for everything else. Lines that name this repository (`tdebarochez/try-nixarchy-macos` in place of `omacom/try-omarchy`) conflict on most merges: keep the fork's value. They are in the app's update check, help and issue links (`macos/Sources`, `macos/Credits.rtf`), the release scripts (`macos/build-app.sh`, `scripts/release.py`, `scripts/publish.py`), their tests, the manual, `README.md` and `docs/releasing.md`. Afterwards, `git grep -n 'omacom/try-omarchy'` lists only links to upstream's issues and PRs, the package's `PKGBUILD`, and the harness.
4. Run `make test` and `tests/harness.test.sh`.
5. Ask the user to type `/try-nixarchy-macos:ship`, which opens the PR on this fork. The PR title is `Merge upstream try-omarchy <short sha>`.
6. Tell the user to merge this PR with a **merge commit**, not a squash. A squash drops the link to upstream's commits, and the next sync conflicts on the same files again.
