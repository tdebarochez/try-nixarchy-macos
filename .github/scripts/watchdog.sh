#!/usr/bin/env bash
# Usage: watchdog.sh SECONDS COMMAND...
# Runs COMMAND. If it outlives SECONDS, lists the processes still running under it, kills them and exits 124.
set -um
limit=$1
shift
"$@" &
group=$!
trap 'kill -9 -- "-$group" 2> /dev/null' EXIT
trap 'exit 143' INT TERM
deadline=$((SECONDS + limit))
while kill -0 "$group" 2> /dev/null; do
  if ((SECONDS >= deadline)); then
    echo "::error::Still running after $limit s, so these processes were killed:"
    ps -A -o pid=,pgid=,etime=,command= | awk -v g="$group" '$2 == g'
    kill -9 -- "-$group"
    exit 124
  fi
  sleep 1
done
wait "$group"
