#!/bin/sh
# Checks that an issue body, on stdin, has the sections CLAUDE.md asks for, in
# order, as `## ` or `### ` headings (the issue form writes `### `). Prints what
# is wrong and exits 1, or exits 0. Used by the Claude hook and the issue workflow.
expected='Intent
Success criteria
Out of scope
Implementation plan
Test plan
Context'
found=$(tr -d '\r' | grep -E '^#{2,3} ' | sed -E 's/^#+ +//; s/ +$//' | grep -Fx "$expected")
[ "$found" = "$expected" ] && exit 0
echo "The issue body needs these sections, in this order, as \`## \` headings:"
echo "$expected" | while read -r s; do
  if echo "$found" | grep -Fxq "$s"; then echo "- $s"; else echo "- $s (missing)"; fi
done
[ "$(echo "$found" | sort -u)" = "$(echo "$expected" | sort)" ] && echo "Every section is there, but out of order or repeated."
exit 1
