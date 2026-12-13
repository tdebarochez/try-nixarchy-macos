#!/bin/bash
#
# End to end on this Mac for the Nixarchy guest: a VM in its own storage folder,
# booted through the built app's run mode (the path the app takes), to the
# Nixarchy login, then a shutdown the way the app quits, and a second boot of
# the same disk. tests/e2e/run.sh is upstream's Omarchy run and needs the
# try-omarchy package and an SSH key the Nixarchy image does not have.
#
#   tests/e2e/nixarchy.sh [--app APP] [--out DIR] [--keep]
#
# --app APP  the built app (default dist/app.noindex/Try Nixarchy.app)
# --out DIR  results, consoles and logs (default .build/e2e/<time>)
# --keep     keep the VM's storage folder afterwards
#
# The VM's window opens on this Mac while the run lasts. A first boot prepares
# the factory disk first, unless the app's own storage folder already has it.
# It takes no screenshot: QEMU's screendump is black under VirGL, so check the
# desktop on the Mac (agents/skills/visual-verification.md).
# Exits 1 when a check fails.

set -euo pipefail

fail() {
  echo "e2e: $*" >&2
  exit 1
}

repo=$(cd "$(dirname "$0")/../.." && pwd -P)
app="$repo/dist/app.noindex/Try Nixarchy.app"
out=""
keep=0
while (($#)); do
  case $1 in
    --app) app=${2:?}; shift 2 ;;
    --out) out=${2:?}; shift 2 ;;
    --keep) keep=1; shift ;;
    -h | --help) sed -n '2,19p' "$0"; exit 0 ;;
    *) fail "unknown option: $1" ;;
  esac
done
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || fail "runs on an Apple Silicon Mac"
[[ -d $app ]] || fail "no app at $app (run make app)"
app=$(cd "$app" && pwd -P)
helper="$app/Contents/MacOS/omarchy-vm-helper"
[[ -x $helper ]] || fail "the app has no helper"
[[ $(/usr/bin/plutil -extract channel raw -o - "$app/Contents/Resources/guest/factory.json") == nixarchy-* ]] ||
  fail "the app's guest is not Nixarchy; tests/e2e/run.sh checks an Omarchy guest"

stamp=$(date +%Y%m%d-%H%M%S)
[[ -n $out ]] || out="$repo/.build/e2e/$stamp"
mkdir -p "$out"
out=$(cd "$out" && pwd -P)
work="$repo/.build/e2e/vm-$stamp"
mkdir -p "$work"
work=$(cd "$work" && pwd -P)
state="$work/state"
results="$out/results.txt"
: >"$results"
t0=$SECONDS
log() { printf '\n==> [%4ds] %s\n' "$((SECONDS - t0))" "$*"; }
pass() { echo "ok   $*" | tee -a "$results"; }
miss() { echo "FAIL $*" | tee -a "$results"; }

launcher_pid=""
stop() {
  exec 7>&- 2>/dev/null
  for _ in $(seq 1 90); do kill -0 "$launcher_pid" 2>/dev/null || break; sleep 1; done
  if kill -0 "$launcher_pid" 2>/dev/null; then
    kill "$launcher_pid"
    wait "$launcher_pid" 2>/dev/null || true
    launcher_pid=""
    return 1
  fi
  wait "$launcher_pid" 2>/dev/null || true
  launcher_pid=""
}
cleanup() {
  local status=$?
  set +e
  [[ -z $launcher_pid ]] || stop
  if ((keep)); then echo "e2e: the VM is kept in $work"; else rm -rf "$work"; fi
  exit "$status"
}
trap cleanup EXIT

run_config=$(/usr/bin/python3 -c 'import json, sys; print(json.dumps({"version": 1, "productName": "Try Nixarchy", "storageRoot": sys.argv[1], "bridges": ["clipboard", "authentication", "camera", "battery", "timezone", "stay-awake"], "network": "shared"}))' "$state")
# The run mode reads its configuration, then commands, until its input closes;
# fd 7 keeps it open for as long as this run wants the VM.
launch() { # log
  rm -f "$work/run-vm.in"
  mkfifo "$work/run-vm.in"
  env OMARCHY_QEMU_GPU_FACTORY_CACHE="$HOME/Library/Application Support/Try Nixarchy/VM/v1/shell-factory" \
    OMARCHY_QEMU_GPU_IMMERSIVE=0 "$helper" --run-vm <"$work/run-vm.in" >"$1.events" 2>"$1" &
  launcher_pid=$!
  exec 7>"$work/run-vm.in"
  printf '%s\n' "$run_config" >&7
}
console="$state/shell/console.log"
# NixOS starts a getty on the virtio console, which reaches console.log.
wait_for_login() { # seconds
  local deadline=$((SECONDS + $1))
  until grep -aq 'login:' "$console" 2>/dev/null; do
    kill -0 "$launcher_pid" 2>/dev/null || return 1
    ((SECONDS < deadline)) || return 1
    sleep 2
  done
}
clean_exit() { # log
  tail -2 "$1.events" | tr -d '\n' | grep -q '"event":"stopping".*"event":"exited","status":0'
}

# --- first boot ---------------------------------------------------------------------------
log "First boot"
boot_start=$SECONDS
launch "$out/launch-1.log"
wait_for_login 1200 || { tail -30 "$out/launch-1.log"; fail "no login prompt within 20 minutes of the first boot"; }
pass "first boot reaches the Nixarchy login in $((SECONDS - boot_start)) s: $(grep -a -m1 'login:' "$console" | tr -d '\r')"
grep -q '"system":"Nixarchy"' "$state/shell/vm.json" && pass "the VM records that it was made from Nixarchy" ||
  miss "vm.json does not name Nixarchy: $(cat "$state/shell/vm.json")"
disk_id=$(stat -f %i "$state/shell/disk.img")

log "Shutdown when the app quits"
if stop; then
  clean_exit "$out/launch-1.log" && pass "closing the run mode's input shuts Nixarchy down cleanly" ||
    miss "the run mode did not shut down cleanly: $(tail -2 "$out/launch-1.log.events" | tr -d '\n')"
else
  miss "the run mode did not stop within 90 s of its input closing"
fi

# --- second boot ----------------------------------------------------------------------------
log "Second boot"
mv "$console" "$out/console-1.log"
boot_start=$SECONDS
launch "$out/launch-2.log"
wait_for_login 600 && pass "second boot reaches the login in $((SECONDS - boot_start)) s" ||
  miss "no login prompt within 10 minutes of the second boot"
[[ $(stat -f %i "$state/shell/disk.img") == "$disk_id" ]] && pass "the second boot uses the same disk" ||
  miss "the second boot made a new disk"
stop || miss "the run mode did not stop within 90 s of its input closing"
cp "$console" "$out/console-2.log" 2>/dev/null || true

failures=$(grep -c '^FAIL' "$results" || true)
echo
echo "Results: $results ($failures failed)"
((failures == 0))
