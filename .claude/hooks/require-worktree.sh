#!/bin/sh
# PreToolUse: refuses, in this repo's main checkout, file edits (Edit|Write|NotebookEdit)
# and git commands that change the checkout (Bash). Each task gets its own worktree,
# made with EnterWorktree.
# It guards against mistakes, not deliberate bypasses.
in=$(cat)
q() { printf '%s\n' "$in" | jq -r "$1"; }  # not echo: macOS sh's echo expands the JSON's \n
if [ "$(q .tool_name)" = Bash ]; then
  # Best effort against a shell: judges the session's cwd, not a `cd`/`git -C` target
  # (Claude Code already refuses git outside a worktree session's own worktree).
  # shellcheck disable=SC2016 # the backticks are literal
  q .tool_input.command | grep -qE '(^|[;&|(`"'\'']|\s)([^ ;&|()`]*/)?git(\s+-[cC]\s+\S+|\s+--(git-dir|work-tree|namespace)\s+\S+|\s+--?[a-z-]+(=\S+)?)*\s+(commit|merge|rebase|reset|checkout|switch|pull|stash|cherry-pick|revert|restore|clean|am|rm|mv|add|apply)\b' || exit 0
  f=$(q .cwd)/.
  what="Git commands that change the checkout"
else
  f=$(q '.tool_input.file_path // .tool_input.notebook_path // empty')
  what="Edits"
fi
[ -n "$f" ] || exit 0
d=$(dirname "$f"); while [ ! -d "$d" ]; do d=$(dirname "$d"); done
top=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || exit 0
common=$(git -C "$d" rev-parse --path-format=absolute --git-common-dir)
[ "$top/.git" = "$common" ] || exit 0  # a linked worktree: allowed
[ "$common" = "$(git -C "$(dirname "$0")" rev-parse --path-format=absolute --git-common-dir)" ] || exit 0  # another repo
echo "$what in the main checkout ($top) are blocked. Call EnterWorktree with a short task name first, then work there." >&2
exit 2
