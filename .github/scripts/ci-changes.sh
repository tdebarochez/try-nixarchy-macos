#!/bin/sh
# Reads changed file names on stdin and prints how many of them CI's jobs check.
# Anything not listed here counts, so a new file runs CI by default.
grep -cvE '^(docs/|manual/|agents/|\.claude/|\.claude-plugin/|plugins/|\.github/ISSUE_TEMPLATE/|\.github/scripts/)|^(README\.md|AGENTS\.md|CLAUDE\.md|CONTRIBUTING\.md|SECURITY\.md|\.github/CODEOWNERS|\.github/ci-budgets|\.github/pull_request_template\.md|\.github/workflows/(issue|harness|nixarchy|nixarchy-image|guest-desktop)\.yml|tests/harness\.test\.sh)$'
[ $? -le 1 ]
