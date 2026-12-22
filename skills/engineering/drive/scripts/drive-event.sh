#!/usr/bin/env bash
# Record a transition of a drive exec run, for the dashboard (drive-dash).
#
# Usage: drive-event.sh <stem>.progress.md <event> [args]
#   phase tasks|review-1|review-2|review-3|completion|done   (also rewrites the log's phase: line)
#   resume
#   task <id> <attempt>
#   review <round> <role> [role ...]
#   findings <critical> <major> <minor> [<role>=<critical>/<major>/<minor> | <role>=failed ...]
#   fixer
#   stopped [task id]
# Roles: quality implementation testing simplification documentation security smells general
#
# When a run starts or resumes it prints the dashboard command, which drive shows to the user.
#
# Appends one JSON line to <stem>.events.jsonl next to the log. Exits non-zero only when the
# phase: line was not rewritten: a resumed run depends on it, while a lost event only costs the
# dashboard some detail and must never stop a run.
set -uo pipefail
export LC_ALL=C

log=${1:-}
event=${2:-}
if [ $# -ge 2 ]; then shift 2; else shift $#; fi

on_error=0
[ "$event" = phase ] && on_error=1

fail() {
  printf 'drive-event: %s\n' "$1" >&2
  exit "$on_error"
}

# Values go into the JSON unescaped, so everything outside these patterns is refused.
count='(0|[1-9][0-9]{0,5})'
roles='(quality|implementation|testing|simplification|documentation|security|smells|general)'
count_re="^$count\$"
role_re="^$roles\$"
result_re="^$roles=(failed|$count/$count/$count)\$"
positive_re='^[1-9][0-9]{0,5}$'
task_re='^[0-9]{1,6}(\.[0-9]{1,6})*$'

expect_args() {
  [ "$1" -eq "$2" ] || fail "$event takes $2 argument(s), got $1"
}

expect_match() {
  [[ $2 =~ $3 ]] || fail "$event: invalid $1: $2"
}

# rewrite_phase <phase>: replace the Setup block's phase: line. Goes through a temporary file and
# mv, because the dashboard may read the log at any moment.
rewrite_phase() {
  local tmp
  tmp=$(mktemp "$log.XXXXXX") || return 1
  if cp -p "$log" "$tmp" &&
    awk -v phase="$1" '
      /^## Log/ { in_log = 1 }
      !in_log && !found && /^- phase:/ { print "- phase: " phase; found = 1; next }
      { print }
      END { exit !found }
    ' "$log" >"$tmp" &&
    mv -f "$tmp" "$log"; then
    return 0
  fi
  rm -f "$tmp"
  return 1
}

# announce: the log is in <git common dir>/drive, and drive-dash is next to this script.
announce() {
  local here common
  command -v python3 >/dev/null 2>&1 || return 0
  here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd) || return 0
  common=$(cd "$(dirname "$log")/.." && pwd) || return 0
  printf 'Dashboard: run this in another terminal: %q --open %q\n' "$here/drive-dash" "${common%/.git}"
}

case $log in
  *[!/].progress.md) ;;
  *) fail "not a progress log: ${log:-(none)}" ;;
esac
[ -f "$log" ] || fail "no such progress log: $log"

fields=""
case $event in
  phase)
    expect_args $# 1
    expect_match phase "$1" '^(tasks|review-[123]|completion|done)$'
    fields=",\"phase\":\"$1\""
    ;;
  resume | fixer)
    expect_args $# 0
    ;;
  task)
    expect_args $# 2
    expect_match "task id" "$1" "$task_re"
    expect_match attempt "$2" "$positive_re"
    fields=",\"task\":\"$1\",\"attempt\":$2"
    ;;
  review)
    [ $# -ge 2 ] || fail "review takes a round and at least one role"
    expect_match round "$1" "$positive_re"
    fields=",\"round\":$1"
    shift
    names=""
    for role in "$@"; do
      expect_match role "$role" "$role_re"
      names="$names,\"$role\""
    done
    fields="$fields,\"reviewers\":[${names#,}]"
    ;;
  findings)
    [ $# -ge 3 ] || fail "findings takes three counts, then one result per role"
    for n in "$1" "$2" "$3"; do expect_match count "$n" "$count_re"; done
    fields=",\"critical\":$1,\"major\":$2,\"minor\":$3"
    shift 3
    results=""
    for result in "$@"; do
      # One misspelled role must not cost the whole round.
      if ! [[ $result =~ $result_re ]]; then
        printf 'drive-event: findings: skipped invalid result: %s\n' "$result" >&2
        continue
      fi
      case ${result#*=} in
        failed) value=null ;;
        *) value="[$(printf '%s' "${result#*=}" | tr / ,)]" ;;
      esac
      results="$results,\"${result%%=*}\":$value"
    done
    fields="$fields,\"results\":{${results#,}}"
    ;;
  stopped)
    if [ $# -gt 0 ]; then
      expect_args $# 1
      expect_match "task id" "$1" "$task_re"
      fields=",\"task\":\"$1\""
    fi
    ;;
  *) fail "unknown event: ${event:-(none)}" ;;
esac

if [ "$event" = phase ]; then
  rewrite_phase "$1" || fail "phase: line not updated in $log"
fi

events="${log%.progress.md}.events.jsonl"
starting=0
if [ "$event" = resume ] || { [ "$event" = phase ] && [ ! -e "$events" ]; }; then starting=1; fi
line="{\"ts\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"event\":\"$event\"$fields}"
{ printf '%s\n' "$line" >>"$events"; } 2>/dev/null ||
  printf 'drive-event: cannot write %s\n' "$events" >&2
if [ "$starting" -eq 1 ]; then announce; fi
exit 0
