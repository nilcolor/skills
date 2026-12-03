#!/usr/bin/env bash
# Tests for scripts/check-skills.sh. Usage: bash scripts/test-check-skills.sh
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
checker="$script_dir/check-skills.sh"

# Fixtures live inside the repo (outside skills/) and are removed on exit.
work="$repo_root/.test-check-skills.$$"
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT

passed=0
failed=0
case_no=0
root=""
out=""
status=0
current=""

# begin <description>: start a test case with a fresh fixture root.
begin() {
  current=$1
  case_no=$((case_no + 1))
  root="$work/case-$case_no"
  mkdir -p "$root/skills"
}

# write_skill <category> <skill> <content>: write skills/<category>/<skill>/SKILL.md.
write_skill() {
  mkdir -p "$root/skills/$1/$2"
  printf '%s' "$3" >"$root/skills/$1/$2/SKILL.md"
}

# skill_md <name> <description>: a SKILL.md with single-line frontmatter.
skill_md() {
  printf -- '---\nname: %s\ndescription: %s\n---\n\n# Body\n' "$1" "$2"
}

# repeat <string> <count>
repeat() {
  local s="" i=0
  while [ "$i" -lt "$2" ]; do
    s="$s$1"
    i=$((i + 1))
  done
  printf '%s' "$s"
}

# run_check [ROOT]: run the checker, with GITHUB_ACTIONS set from $gha.
# The checker's output is always captured, never echoed raw: under GitHub Actions
# fixture "::error" lines would otherwise turn into fake PR annotations.
gha=""
run_check() {
  set +e
  out=$(GITHUB_ACTIONS="$gha" bash "$checker" "$@" 2>&1)
  status=$?
  set -e
}

fail() {
  failed=$((failed + 1))
  printf 'FAIL: %s\n  %s\n  exit status: %s\n  output:\n' "$current" "$1" "$status"
  printf '%s\n' "${out//::/: :}" | sed 's/^/    /'
}

ok() {
  passed=$((passed + 1))
}

# expect_status <code> [substring...]: exit <code> and output contains every substring.
expect_status() {
  local code=$1 s
  shift
  if [ "$status" -ne "$code" ]; then
    fail "expected exit $code"
    return
  fi
  for s in "$@"; do
    case "$out" in
      *"$s"*) ;;
      *) fail "expected output to contain: $s"; return ;;
    esac
  done
  ok
}

# expect_absent <substring>: output does not contain substring.
expect_absent() {
  case "$out" in
    *"$1"*) fail "expected output not to contain: $1" ;;
    *) ok ;;
  esac
}

# --- success cases ---

begin "valid single-line skill"
write_skill engineering foo "$(skill_md foo 'Does foo things.')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "quoted values"
write_skill engineering foo "$(printf -- '---\nname: "foo"\ndescription: '"'"'Does foo: things.'"'"'\n---\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "folded description"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: >\n  Does foo\n  things.\nlicense: MIT\n---\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "literal strip description"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: |-\n  Does foo\n\n  things.\n---\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "name after a folded description"
write_skill engineering foo "$(printf -- '---\ndescription: >\n  Does foo\n  things.\nname: foo\n---\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "description on the next line"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription:\n  Does foo\n  things.\n---\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "trailing comments"
write_skill engineering foo "$(printf -- '---\nname: foo # the name\ndescription: "Does # foo." # c\n---\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "nested keys are ignored"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: Does foo.\nmetadata:\n  name: other\n  description: ""\n---\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "CRLF line endings"
write_skill engineering foo "$(printf -- '---\r\nname: foo\r\ndescription: Does foo.\r\n---\r\n')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "multiple categories"
write_skill engineering foo "$(skill_md foo 'Does foo.')"
write_skill engineering bar-2 "$(skill_md bar-2 'Does bar.')"
write_skill writing baz "$(skill_md baz 'Does baz.')"
run_check "$root"
expect_status 0 "ok: 3 skills checked"

begin "name of exactly 64 chars"
name64=$(repeat a 64)
write_skill engineering "$name64" "$(skill_md "$name64" 'Long name.')"
run_check "$root"
expect_status 0 "ok: 1 skills checked"

begin "description of exactly 1024 bytes"
write_skill engineering foo "$(skill_md foo "$(repeat a 1024)")"
run_check "$root"
expect_status 0

begin "multibyte description of exactly 1024 bytes"
write_skill engineering foo "$(skill_md foo "$(repeat 'é' 512)")"
run_check "$root"
expect_status 0

begin "no annotations on success under GitHub Actions"
write_skill engineering foo "$(skill_md foo 'Does foo.')"
gha=true
run_check "$root"
gha=""
expect_status 0 "ok: 1 skills checked"
expect_absent "::error"

begin "real repo passes (default root)"
run_check
expect_status 0 "skills checked"

begin "real repo passes (explicit root)"
run_check "$repo_root"
expect_status 0 "skills checked"

# --- error cases ---

begin "no frontmatter"
write_skill engineering foo "$(printf '# Foo\n\nname: foo\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: missing frontmatter"

begin "empty SKILL.md"
write_skill engineering foo ""
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: missing frontmatter"

begin "unclosed frontmatter"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: Does foo.\n\n# Body\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: unclosed frontmatter"

begin "name mismatch"
write_skill engineering drive "$(skill_md driver 'Drives.')"
run_check "$root"
expect_status 1 'skills/engineering/drive/SKILL.md: name "driver" does not match directory "drive"'

begin "missing name"
write_skill engineering foo "$(printf -- '---\ndescription: Does foo.\n---\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: missing name"

begin "empty name"
write_skill engineering foo "$(printf -- '---\nname: ""\ndescription: Does foo.\n---\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: name is empty"

for bad in Foo foo_bar 'foo.bar' -foo foo- foo--bar; do
  begin "invalid name $bad"
  write_skill engineering "$bad" "$(skill_md "$bad" 'Bad name.')"
  run_check "$root"
  expect_status 1 "skills/engineering/$bad/SKILL.md: name \"$bad\" is invalid"
done

begin "name longer than 64 chars"
name65=$(repeat a 65)
write_skill engineering "$name65" "$(skill_md "$name65" 'Long name.')"
run_check "$root"
expect_status 1 "name \"$name65\" is longer than 64 characters"

begin "missing description"
write_skill engineering foo "$(printf -- '---\nname: foo\n---\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: missing description"

begin "empty description"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription:\n---\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: description is empty"

begin "empty quoted description"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: ""\n---\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: description is empty"

begin "empty folded description"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: >\nlicense: MIT\n---\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: description is empty"

begin "description longer than 1024 bytes"
write_skill engineering foo "$(skill_md foo "$(repeat a 1025)")"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: description is longer than 1024 bytes (1025)"

begin "multibyte description over 1024 bytes"
write_skill engineering foo "$(skill_md foo "$(repeat 'é' 513)")"
run_check "$root"
expect_status 1 "description is longer than 1024 bytes (1026)"

begin "multibyte description under 1024 chars but over 1024 bytes"
write_skill engineering foo "$(skill_md foo "$(repeat 'é' 600)")"
run_check "$root"
expect_status 1 "description is longer than 1024 bytes (1200)"

begin "folded description over 1024 bytes"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: >-\n  %s\n  %s\n---\n' "$(repeat a 600)" "$(repeat b 600)")"
run_check "$root"
expect_status 1 "description is longer than 1024 bytes (1201)"

begin "empty literal description"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: |\n\nlicense: MIT\n---\n')"
run_check "$root"
expect_status 1 "skills/engineering/foo/SKILL.md: description is empty"

begin "literal strip description over 1024 bytes"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: |-\n  %s\n  %s\n---\n' "$(repeat a 600)" "$(repeat b 600)")"
run_check "$root"
expect_status 1 "description is longer than 1024 bytes (1201)"

begin "plain multi-line description over 1024 bytes"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: Short\n  %s\n---\n' "$(repeat a 1100)")"
run_check "$root"
expect_status 1 "description is longer than 1024 bytes (1106)"

begin "next-line description over 1024 bytes"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription:\n  %s\n\n  %s\n---\n' "$(repeat a 600)" "$(repeat b 600)")"
run_check "$root"
expect_status 1 "description is longer than 1024 bytes (1201)"

begin "quoted multi-line description over 1024 bytes"
write_skill engineering foo "$(printf -- '---\nname: foo\ndescription: "%s\n  %s"\n---\n' "$(repeat a 600)" "$(repeat b 600)")"
run_check "$root"
expect_status 1 "description is longer than 1024 bytes (1201)"

begin "skill directory without SKILL.md"
mkdir -p "$root/skills/engineering/orphan"
run_check "$root"
expect_status 1 "skills/engineering/orphan: directory has no SKILL.md"

begin "no skills directory"
rmdir "$root/skills"
run_check "$root"
expect_status 1 "no skills/ directory"

begin "root directory not found"
run_check "$work/does-not-exist"
expect_status 1 "root directory not found: $work/does-not-exist"

begin "several failures reported together"
write_skill engineering foo "$(skill_md bar 'Mismatch.')"
write_skill engineering baz "$(printf -- '---\nname: baz\n---\n')"
write_skill writing ok "$(skill_md ok 'Fine.')"
mkdir -p "$root/skills/writing/orphan"
run_check "$root"
expect_status 1 \
  'skills/engineering/foo/SKILL.md: name "bar" does not match directory "foo"' \
  "skills/engineering/baz/SKILL.md: missing description" \
  "skills/writing/orphan: directory has no SKILL.md" \
  "3 errors"

begin "no annotations outside GitHub Actions"
write_skill engineering foo "$(skill_md bar 'Mismatch.')"
run_check "$root"
expect_status 1 'skills/engineering/foo/SKILL.md: name "bar" does not match directory "foo"'
expect_absent "::error"

begin "annotations under GitHub Actions"
write_skill engineering foo "$(skill_md bar 'Mismatch.')"
mkdir -p "$root/skills/engineering/orphan"
gha=true
run_check "$root"
gha=""
expect_status 1 \
  'skills/engineering/foo/SKILL.md: name "bar" does not match directory "foo"' \
  '::error file=skills/engineering/foo/SKILL.md::name "bar" does not match directory "foo"' \
  '::error file=skills/engineering/orphan::directory has no SKILL.md'

begin "annotation message escaping"
write_skill engineering ab "$(skill_md 'a%b' 'Percent.')"
gha=true
run_check "$root"
gha=""
expect_status 1 \
  'skills/engineering/ab/SKILL.md: name "a%b" is invalid' \
  '::error file=skills/engineering/ab/SKILL.md::name "a%25b" is invalid' \
  '::error file=skills/engineering/ab/SKILL.md::name "a%25b" does not match directory "ab"'

begin "annotation file property escaping"
write_skill engineering 'x,y:z%' "$(skill_md x-y-z 'Odd directory.')"
gha=true
run_check "$root"
gha=""
expect_status 1 \
  'skills/engineering/x,y:z%/SKILL.md: name "x-y-z" does not match directory "x,y:z%"' \
  '::error file=skills/engineering/x%2Cy%3Az%25/SKILL.md::name "x-y-z" does not match directory "x,y:z%25"'

printf '%s passed, %s failed\n' "$passed" "$failed"
[ "$failed" -eq 0 ]
