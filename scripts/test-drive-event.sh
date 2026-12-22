#!/usr/bin/env bash
# Tests for drive's drive-event.sh. Usage: bash scripts/test-drive-event.sh
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
drive_event="$script_dir/../skills/engineering/drive/scripts/drive-event.sh"

work=$(mktemp -d)
trap 'chmod -R u+w "$work"; rm -rf "$work"' EXIT

passed=0
failed=0
case_no=0
current=""
log=""
events=""
out=""
status=0

ok() { passed=$((passed + 1)); }

not_ok() {
  failed=$((failed + 1))
  printf 'FAIL: %s: %s\n' "$current" "$1" >&2
}

# begin <description>: start a test case with a fresh progress log, in a path with a space.
begin() {
  current=$1
  case_no=$((case_no + 1))
  mkdir -p "$work/case $case_no"
  log="$work/case $case_no/20260101-demo.progress.md"
  events="$work/case $case_no/20260101-demo.events.jsonl"
  printf '%s\n' '# drive: 20260101-demo' '' '## Setup' '- plan: /x/plan.md' '- archive: ' \
    '- phase: tasks' '' '## Log' '### task 1: Demo' '- phase: quoted in the log' >"$log"
}

run() {
  status=0
  out=$("$drive_event" "$log" "$@" 2>&1) || status=$?
}

expect_status() {
  if [ "$status" -eq "$1" ]; then ok; else not_ok "exit $status, expected $1 ($out)"; fi
}

expect_output() {
  case $out in
    *"$1"*) ok ;;
    *) not_ok "output lacks '$1': $out" ;;
  esac
}

# expect_event <json after the ts field>: the last event line, with a UTC timestamp.
expect_event() {
  local last re='^\{"ts":"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z",(.*)$'
  last=$(tail -n 1 "$events" 2>/dev/null || true)
  if [[ $last =~ $re ]] && [ "${BASH_REMATCH[1]}" = "$1" ]; then ok; else not_ok "event: $last"; fi
}

expect_no_events() {
  if [ ! -e "$events" ]; then ok; else not_ok "unexpected events: $(cat "$events")"; fi
}

# expect_files <count>: files next to the log, itself included; more means a leftover temporary file.
expect_files() {
  local got
  got=$(find "$(dirname "$log")" -type f | wc -l | tr -d ' ')
  if [ "$got" = "$1" ]; then ok; else not_ok "$got files, expected $1"; fi
}

expect_phase() {
  local got
  got=$(grep -m 1 '^- phase:' "$log")
  if [ "$got" = "- phase: $1" ]; then ok; else not_ok "phase line: $got"; fi
}

# accepts <expected json> <args...>
accepts() {
  local json=$1
  shift
  begin "accepts: $*"
  run "$@"
  expect_status 0
  expect_event "$json"
}

# rejects <message> <args...>: refused with a message, but never a reason to stop the run.
rejects() {
  local message=$1
  shift
  begin "rejects: $*"
  run "$@"
  expect_status 0
  expect_output "$message"
  expect_no_events
}

accepts '"event":"resume"}' resume
accepts '"event":"fixer"}' fixer
accepts '"event":"stopped"}' stopped
accepts '"event":"stopped","task":"3"}' stopped 3
accepts '"event":"task","task":"3","attempt":1}' task 3 1
accepts '"event":"task","task":"2.1","attempt":2}' task 2.1 2
accepts '"event":"review","round":2,"reviewers":["quality","implementation"]}' review 2 quality implementation
accepts '"event":"review","round":1,"reviewers":["general"]}' review 1 general
accepts '"event":"findings","critical":0,"major":2,"minor":10,"results":{}}' findings 0 2 10
accepts '"event":"findings","critical":0,"major":2,"minor":10,"results":{"quality":[0,2,10],"security":null}}' \
  findings 0 2 10 quality=0/2/10 security=failed

rejects 'unknown event' nonsense
rejects 'takes 2' task 3
rejects 'takes 0' fixer now
rejects 'takes 1' stopped 3 because
rejects 'invalid task id' task '3"' 1
rejects 'invalid task id' task '3.' 1
rejects 'invalid task id' task $'3\n4' 1
rejects 'invalid attempt' task 3 0
rejects 'at least one role' review 1
rejects 'invalid role' review 1 6
rejects 'invalid role' review 1 quality,testing
rejects 'invalid role' review 1 quality 'x"y'
rejects 'three counts' findings 0 0
rejects 'invalid count' findings 0 0 08
rejects 'invalid count' findings 0 0 -1

for bad in quality quality=1/2 quality=0/01/0 docs=0/0/0 'quality=0/0/0"'; do
  begin "findings without the bad result: $bad"
  run findings 0 1 0 "$bad" security=0/1/0
  expect_status 0
  expect_output "skipped invalid result: $bad"
  expect_event '"event":"findings","critical":0,"major":1,"minor":0,"results":{"security":[0,1,0]}}'
done

for phase in review-1 review-2 review-3 completion 'done' tasks; do
  begin "phase $phase"
  before=$(grep -v '^- phase: tasks$' "$log")
  run phase "$phase"
  expect_status 0
  expect_event "\"event\":\"phase\",\"phase\":\"$phase\"}"
  expect_phase "$phase"
  if [ "$(grep -v "^- phase: $phase\$" "$log")" = "$before" ]; then ok; else not_ok "other lines changed"; fi
  expect_files 2
done

# expect_dashboard <path>: the output ends with a command that shell-parses back to this path.
expect_dashboard() {
  local command_line words
  command_line=$(printf '%s\n' "$out" | sed -n 's/^Dashboard: run this in another terminal: //p')
  eval "words=($command_line)"
  if [ "${#words[@]}" -eq 3 ] && [ -x "${words[0]}" ] && [ "${words[1]}" = --open ] && [ "${words[2]}" = "$1" ]; then
    ok
  else
    not_ok "dashboard line: $out"
  fi
}

begin "the dashboard command is printed when a run starts or resumes, and only then"
mkdir -p "$work/my app/.git/drive"
mv "$log" "$work/my app/.git/drive/"
log="$work/my app/.git/drive/20260101-demo.progress.md"
app=$(cd "$work/my app" && pwd)
run phase tasks
expect_dashboard "$app"
for args in 'phase tasks' 'task 1 1' 'review 1 quality' 'findings 0 0 0' fixer stopped 'phase done'; do
  # shellcheck disable=SC2086 # split into arguments on purpose
  run $args
  if [ -z "$out" ]; then ok; else not_ok "$args printed: $out"; fi
done
run resume
expect_dashboard "$app"

begin "events are appended"
run task 1 1
run task 2 1
if [ "$(wc -l <"$events" | tr -d ' ')" = 2 ]; then ok; else not_ok "$(cat "$events")"; fi

begin "the log keeps its permissions"
chmod 640 "$log"
run phase review-1
case $(ls -l "$log") in -rw-r-----*) ok ;; *) not_ok "$(ls -l "$log")" ;; esac

begin "an unknown phase fails"
run phase review-4
expect_status 1
expect_output 'invalid phase'
expect_phase tasks
expect_no_events

begin "a log without a phase: line in Setup fails"
grep -v '^- phase: tasks$' "$log" >"$log.new"
mv "$log.new" "$log"
run phase review-1
expect_status 1
expect_output 'phase: line not updated'
expect_no_events
expect_files 1
if grep -q '^- phase: quoted in the log$' "$log"; then ok; else not_ok "the Log section was changed"; fi

begin "a missing log: phase fails, other events do not"
rm "$log"
run phase review-1
expect_status 1
run task 1 1
expect_status 0
expect_output 'no such progress log'
expect_no_events

begin "not a progress log"
log="$work/notes.md"
: >"$log"
run fixer
expect_status 0
expect_output 'not a progress log'

begin "a progress log without a stem"
log="$work/.progress.md"
: >"$log"
run fixer
expect_status 0
expect_output 'not a progress log'

begin "an unwritable events file does not fail the phase"
mkdir "$events"
run phase review-2
expect_status 0
expect_output 'cannot write'
expect_phase review-2

begin "no arguments"
status=0
out=$("$drive_event" 2>&1) || status=$?
expect_status 0
expect_output 'not a progress log'

printf '%d passed, %d failed\n' "$passed" "$failed"
[ "$failed" -eq 0 ]
