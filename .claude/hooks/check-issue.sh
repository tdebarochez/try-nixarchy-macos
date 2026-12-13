#!/bin/sh
# PreToolUse (Bash): every `gh issue create`, and every `gh issue edit` that sets
# the body, must read it from a file (--body-file/-F <literal path>) that passes
# .github/scripts/check-issue.sh, and `create` must name this fork with --repo:
# gh may otherwise pick the upstream remote. Bodies sent another way (gh api,
# the web) are caught afterwards by the issue workflow.
# It guards against mistakes, not deliberate bypasses; the issue workflow is the backstop.
in=$(cat)
q() { printf '%s\n' "$in" | jq -r "$1"; }  # not echo: macOS sh's echo expands backslashes
has() { printf '%s\n' "$2" | grep -qE "$1"; }
refuse() { echo "gh issue: $1 See \"GitHub issues\" in CLAUDE.md." >&2; exit 2; }
# shellcheck disable=SC2016 # the backticks are literal
issue='(^|[;&|(`"'\'']|\s)([^ ;&|()`]*/)?gh\s+issue\s+'

cmd=$(q .tool_input.command | awk '{ if (sub(/\\$/, "")) printf "%s ", $0; else print }')
has "${issue}(create|new|edit)\b" "$cmd" || exit 0

# One line per `gh issue create|new|edit` call, cut at shell operators and at
# each gh. The quoted values of flags that carry neither a body nor a repo are
# blanked, so a title such as 'Fix -R' is not read as a flag.
# shellcheck disable=SC2016 # the backticks are literal
calls=$(printf '%s\n' "$cmd" \
  | sed -E "s/(--title|-t|--label|-l|--assignee|-a|--milestone|-m|--project|-p)[ =]*(\"[^\"]*\"|'[^']*')/\1 x/g" \
  | awk '{ gsub(/&&|\|\||[;|]/, "\n"); gsub(/[(`"'\''[:space:]]([^ ;&|()`]*\/)?gh[[:space:]]/, "\n&"); print }' \
  | grep -E "${issue}(create|new|edit)\b")

printf '%s\n' "$calls" | while read -r c; do
  has '\s(--body(\s|=)|-b)' "$c" && refuse "write the body to a file and pass it with --body-file <literal path> (not --body or -b), so its sections can be checked."
  if has "${issue}(create|new)\b" "$c"; then
    repos=$(printf '%s\n' "$c" | grep -oE "\s(--repo[ =]+|-R[ =]*)[\"']?[^ \"';&|)]*" | sed -E "s/^[[:space:]]*(--repo|-R)[ =]*[\"']?//")
    [ -n "$repos" ] || refuse "pass --repo tdebarochez/try-nixarchy-macos, so the issue never goes to the upstream remote."
    if printf '%s\n' "$repos" | grep -qviE '^([^/]+/)?tdebarochez/try-nixarchy-macos$'; then
      refuse "issues go to this fork, tdebarochez/try-nixarchy-macos, only."
    fi
  elif ! has '\s(--body-file|-F)' "$c"; then
    continue  # an edit that leaves the body alone
  fi
  files=$(printf '%s\n' "$c" | grep -oE "\s(--body-file|-F)[ =]*(\"[^\"]*\"|'[^']*'|[^ ;&|)]+)" | sed -E 's/^[[:space:]]*(--body-file|-F)[ =]*//' | tr -d "\"'")
  [ -n "$files" ] || refuse "write the body to a file and pass it with --body-file <literal path>."
  printf '%s\n' "$files" | while read -r f; do
    [ "$f" != - ] || refuse "pass the body as a file, not on stdin."
    case $f in /*) ;; *) f="$(q .cwd)/$f" ;; esac
    [ -r "$f" ] || refuse "cannot read the body file $f. Pass a literal path, without variables."
    "$(dirname "$0")/../../.github/scripts/check-issue.sh" < "$f" >&2 || exit 2
  done || exit 2
done || exit 2
