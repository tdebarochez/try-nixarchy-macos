#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
budgets=${CI_BUDGETS:-.github/ci-budgets}
summary=${GITHUB_STEP_SUMMARY:-/dev/null}
run="repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"

started=$(gh api "$run" --jq .run_started_at)
jobs=$(gh api "$run/attempts/${GITHUB_RUN_ATTEMPT:-1}/jobs?per_page=100")
rows=$(printf '%s' "$jobs" | jq -r --rawfile budgets "$budgets" --arg started "$started" '
  ($budgets | split("\n") | map(select(test("\\S")) | . as $line | capture("^(?<name>.+?)\\s+(?<target>[0-9]+)\\s+(?<budget>[0-9]+)\\s*$") // error("cannot read this line of the budgets file: " + $line)) | INDEX(.name)) as $limits
  | ($started | fromdateiso8601) as $start
  | [.jobs[] | select(.completed_at != null and .conclusion != "skipped")] as $done
  | ($done | map(select((.started_at | fromdateiso8601) >= $start) | .completed_at | fromdateiso8601)) as $ends
  | ($done | map({name, seconds: ((.completed_at | fromdateiso8601) - (.started_at | fromdateiso8601))}))
    + if $ends == [] then [] else [{name: "run", seconds: (($ends | max) - $start)}] end
  | .[] | [.name, .seconds, ($limits[.name].target // ""), ($limits[.name].budget // "")] | @tsv')

tab=$(printf '\t')
over=0
{
  echo "| Job | Time (s) | Target (s) | Budget (s) | Verdict |"
  echo "| --- | --- | --- | --- | --- |"
} >> "$summary"
while IFS=$tab read -r name seconds target budget; do
  [ -n "$name" ] || continue
  if [ -z "$budget" ]; then
    verdict="no budget"
    echo "::warning::$name has no target or budget in $budgets"
  elif [ "$seconds" -gt "$budget" ]; then
    verdict="over budget"
    over=1
    echo "::error::$name took ${seconds} s, over its ${budget} s budget"
  elif [ "$seconds" -gt "$target" ]; then
    verdict="over target"
    echo "::warning::$name took ${seconds} s, over its ${target} s target"
  else
    verdict=ok
  fi
  echo "| $name | $seconds | $target | $budget | $verdict |" >> "$summary"
done <<EOF
$rows
EOF
exit $over
