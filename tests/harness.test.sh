#!/bin/sh
set -u
cd "$(dirname "$0")/.." || exit 1
check=.github/scripts/check-issue.sh
fail=0
expect() {
  if [ "$1" = "$2" ]; then echo "ok   $3"; else echo "FAIL $3 (exit $2, expected $1)"; fail=1; fi
}

form=$(sed -nE 's/^ +label: +//p' .github/ISSUE_TEMPLATE/task.yml | sed 's/^/### /')
printf '%s\n' "$form" | "$check" > /dev/null; expect 0 $? "the Task form's labels pass the checker"

full=$(printf '## %s\ntext\n\n' Intent 'Success criteria' 'Out of scope' 'Implementation plan' 'Test plan' Context)
printf '%s\n' "$full" | "$check" > /dev/null; expect 0 $? "a body with every section passes"
printf '%s\n' "$full" | grep -v '^## Test plan' | "$check" > /dev/null; expect 1 $? "a missing section fails"
printf '%s\n' "$full" | sed 's/Intent/Context/' | "$check" > /dev/null; expect 1 $? "a repeated section fails"

hook() { jq -n --arg c "$1" --arg d "$PWD" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d}' | .claude/hooks/check-issue.sh 2> /dev/null; }
body=$(mktemp); printf '%s\n' "$full" > "$body"
bad=$(mktemp); echo '## Intent' > "$bad"
fork="--repo tdebarochez/try-nixarchy-macos"
hook "gh issue create $fork --body-file $body"; expect 0 $? "the hook accepts a valid body file"
hook "gh issue edit 3 --add-label task"; expect 0 $? "the hook ignores an edit that keeps the body"
hook "gh issue create $fork --body 'x'"; expect 2 $? "the hook refuses an inline body"
hook "printf 'x\\c'; gh issue create $fork --body 'x'"; expect 2 $? "a backslash escape does not hide the command"
hook "/opt/homebrew/bin/gh issue create $fork --body 'x'"; expect 2 $? "a full path to gh does not hide the command"
hook "echo \`gh issue create $fork --body 'x'\`"; expect 2 $? "backticks do not hide the command"
hook "gh issue create $fork --body-file $body && gh issue edit 1 --body 'x'"; expect 2 $? "an inline body chained after a valid one is refused"
hook "gh issue create $fork --body-file $body && gh issue edit 1 --body-file $bad"; expect 2 $? "every body file is checked"
hook "gh issue create --body-file $body"; expect 2 $? "create without --repo is refused"
hook "gh issue create -R omacom/try-omarchy --body-file $body"; expect 2 $? "create on omacom is refused"
hook "sh -c 'gh issue create $fork --body x'"; expect 2 $? "a single quote does not hide the command"
hook "bash -c \"gh issue create $fork --body x\""; expect 2 $? "a double quote does not hide the command"
hook "gh issue create --repo github.com/omacom/try-omarchy --body-file $body"; expect 2 $? "a host before omacom is refused"
hook "gh issue create --repo OmaCom/try-omarchy --body-file $body"; expect 2 $? "omacom in another case is refused"
hook "gh issue create --repo someone/else --body-file $body"; expect 2 $? "create on a repo other than the fork is refused"
hook "gh issue create $fork --body-file $body && gh issue create -R someone/else --body-file $body"; expect 2 $? "every create in a chain must name the fork"
hook "gh issue create --repo=github.com/TdeBarochez/Try-Nixarchy-Macos --body-file $body"; expect 0 $? "the fork with a host, in any case, is accepted"
hook "gh issue create -R 'tdebarochez/try-nixarchy-macos' --body-file $body"; expect 0 $? "the fork in quotes is accepted"
hook "gh issue edit 1 -b\"x\""; expect 2 $? "an inline body attached to -b is refused"
hook "gh issue create $fork -F$body"; expect 0 $? "a valid body file attached to -F is accepted"
hook "gh issue create $fork -F$bad"; expect 2 $? "a body file attached to -F is checked"
hook "gh issue create \\
  $fork \\
  --body-file $body"; expect 0 $? "a create split over lines is accepted"
hook "gh issue create \\
  $fork \\
  --body 'x'"; expect 2 $? "an inline body on a continuation line is refused"
hook "gh issue create $fork --title 'Support the -b flag' --body-file $body"; expect 0 $? "-b inside a title is not a body"
hook "gh issue create $fork --title 'Fix -R handling' --body-file $body"; expect 0 $? "-R inside a title is not a repo"
hook "grep -F x README.md && gh issue create $fork --body-file $body"; expect 0 $? "-F of another command is not a body file"
hook "gh issue create $fork --body-file $body && grep -F x README.md"; expect 0 $? "-F of a later command is not a body file"
hook "gh issue create $fork --body-file $body && ls -R"; expect 0 $? "-R of a later command is not a repo"
hook "gh issue create --body-file $body && echo --repo tdebarochez/try-nixarchy-macos"; expect 2 $? "--repo of a later command does not count"
hook "gh issue comment 1 --body 'thanks' && gh issue edit 2 --add-label task"; expect 0 $? "a comment body does not make a label edit a body edit"
rm -f "$body" "$bad"

for j in .claude/settings.json .claude-plugin/marketplace.json plugins/try-nixarchy-macos/.claude-plugin/plugin.json; do
  jq empty "$j" 2> /dev/null; expect 0 $? "$j is valid JSON"
done
while read -r c; do
  env -u CLAUDE_PROJECT_DIR sh -c "test -x $c"; expect 0 $? "$c resolves without the session's launch folder"
done <<EOF
$(jq -r '.hooks[][].hooks[].command' .claude/settings.json)
EOF
skill=plugins/try-nixarchy-macos/skills/ship/SKILL.md
src=$(jq -r '.plugins[] | select(.name == "try-nixarchy-macos") | .source' .claude-plugin/marketplace.json)
[ -f "$src/skills/ship/SKILL.md" ] && r=0 || r=1; expect 0 $r "the marketplace points at the plugin that holds the ship skill"
head -n1 "$skill" | grep -qx -- '---' && grep -qx 'disable-model-invocation: true' "$skill"; expect 0 $? "only the user can start the ship skill"

changes() { printf '%s\n' "$@" | .github/scripts/ci-changes.sh; }
expect 0 "$(changes docs/nixarchy/README.md manual/README.md .github/CODEOWNERS .github/ci-budgets .github/workflows/harness.yml CLAUDE.md)" "CI skips a docs and tooling change"
expect 0 "$(printf '' | .github/scripts/ci-changes.sh)" "CI skips an empty change"
expect 1 "$(changes docs/architecture.md macos/build-app.sh)" "CI runs for a change under macos/"
expect 1 "$(changes guest/package/README.md)" "CI runs for the package's README"
expect 2 "$(changes .github/workflows/ci.yml LICENSE)" "CI runs for its own workflow and the LICENSE"
expect 1 "$(changes .github/workflows/nixarchy-image.yml)" "CI runs for the image workflow, whose tag check make test covers"

speed=$(mktemp -d)
printf '%s\n' '#!/bin/sh' 'case "$*" in *"/jobs"*) [ -z "${GH_FAIL:-}" ] && cat "$JOBS" ;; *) echo 2026-01-01T00:00:00Z ;; esac' > "$speed/gh"
chmod +x "$speed/gh"
printf '%s\n' 'Fast 10 20' 'Slow job 100 200' 'run 300 400' > "$speed/budgets"
jobs() {
  printf '%s\n' "$@" | jq -Rn '{jobs: [inputs | split("|") | {name: .[0], conclusion: (.[2] | select(. != "")), started_at: ("2026-01-01T00:00:00Z"), completed_at: (if .[1] == "" then null else (1767225600 + (.[1] | tonumber) | todate) end)}]}' > "$speed/jobs.json"
  out=$(JOBS="$speed/jobs.json" CI_BUDGETS="${CI_BUDGETS:-$speed/budgets}" GITHUB_REPOSITORY=o/r GITHUB_RUN_ID=1 GITHUB_STEP_SUMMARY="$speed/summary" PATH="$speed:$PATH" .github/scripts/ci-speed.sh)
}
jobs 'Fast|5|success' 'Slow job|50|failure' 'speed||'; r=$?; [ $r = 0 ] && [ -z "$out" ] && grep -q '| Slow job | 50 | 100 | 200 | ok |' "$speed/summary"; expect 0 $? "jobs under their targets pass silently and fill the summary"
jobs 'Fast|15|success' 'Slow job|50|success'; r=$?; [ $r = 0 ] && echo "$out" | grep -q '^::warning::Fast took 15 s'; expect 0 $? "a job over its target warns and passes"
jobs 'Fast|5|success' 'Slow job|250|cancelled'; r=$?; [ $r = 1 ] && echo "$out" | grep -q '^::error::Slow job took 250 s'; expect 0 $? "a job over its budget fails"
jobs 'Fast|5|success' 'Slow job|50|success' 'Docs only|999|skipped'; r=$?; [ $r = 0 ] && ! grep -q 'Docs only' "$speed/summary"; expect 0 $? "a skipped job is left out"
jobs 'Fast|5|success' 'New job|5|success'; r=$?; [ $r = 0 ] && echo "$out" | grep -q '^::warning::New job has no target or budget'; expect 0 $? "a job with no budget warns"
jobs 'Fast|5|success' 'Slow job|50|success' 'Late|500|success'; echo "$out" | grep -q '^::error::run took 500 s'; expect 0 $? "a run over its budget fails"
(GH_FAIL=1 jobs 'Fast|5|success' 2> /dev/null); expect 1 $? "a failed jobs request fails"
echo 'Fast 10' >> "$speed/budgets"; jobs 'Fast|5|success' 2> /dev/null; expect 5 $? "a malformed budgets line fails"
(CI_BUDGETS=.github/ci-budgets jobs 'Guest contracts (Linux)|5|success' 2> /dev/null); expect 0 $? "the real budgets file reads"
rm -rf "$speed"

main=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
worktree() { jq -n --arg c "$1" --arg d "$main" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d}' | .claude/hooks/require-worktree.sh 2> /dev/null; }
worktree "git status"; expect 0 $? "git status in the main checkout is allowed"
worktree "sh -c 'git reset --hard'"; expect 2 $? "a quote does not hide a git command in the main checkout"

watchdog=.github/scripts/watchdog.sh
$watchdog 5 true; expect 0 $? "the watchdog passes a command that finishes"
$watchdog 5 sh -c 'exit 3'; expect 3 $? "the watchdog keeps a failing command's status"
start=$(date +%s)
out=$($watchdog 1 sh -c 'sleep 31 & wait'); expect 124 $? "the watchdog stops a command that hangs"
[ $(($(date +%s) - start)) -lt 10 ]; expect 0 $? "the watchdog stops it on time"
echo "$out" | grep -q 'sleep 31'; expect 0 $? "the watchdog names the process that hung"
pgrep -f 'sleep 31' > /dev/null; expect 1 $? "the watchdog kills the hung process's children"
$watchdog 30 sh -c 'sleep 32 & wait' & stopped=$!
sleep 1; kill -TERM $stopped; wait $stopped
pgrep -f 'sleep 32' > /dev/null; expect 1 $? "stopping the watchdog stops the command"

exit $fail
