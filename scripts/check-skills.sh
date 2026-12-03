#!/usr/bin/env bash
# Validate the frontmatter of every skills/<category>/<skill>/SKILL.md.
# Usage: scripts/check-skills.sh [ROOT]   (ROOT defaults to the repository root)
# Reports every problem as "<path>: <message>" and exits 1 if there is any.
set -euo pipefail

# Byte semantics everywhere: description length is measured in bytes, and
# character ranges in patterns stay ASCII.
export LC_ALL=C

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=${1:-"$script_dir/.."}
if ! root=$(cd "$root" 2>/dev/null && pwd); then
  printf 'error: root directory not found: %s\n' "${1:-}" >&2
  exit 1
fi

if [ ! -d "$root/skills" ]; then
  printf 'error: no skills/ directory under %s\n' "$root" >&2
  exit 1
fi

name_re='^[a-z0-9]+(-[a-z0-9]+)*$'
max_name=64
max_description=1024
errors=0
checked=0

# report <path> <message>
report() {
  printf '%s: %s\n' "$1" "$2" >&2
  if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
    local msg=${2//[%]/%25}
    printf '::error file=%s::%s\n' "$1" "$msg"
  fi
  errors=$((errors + 1))
}

# Prints six lines: status (ok|noopen|unclosed), has_name, name, has_description,
# description, description length in bytes.
parse_frontmatter() {
  awk '
    function trim(s) {
      sub(/^[ \t]+/, "", s)
      sub(/[ \t]+$/, "", s)
      return s
    }
    function unquote(s) {
      s = trim(s)
      if (length(s) >= 2) {
        q = substr(s, 1, 1)
        if ((q == "\"" || q == "\047") && substr(s, length(s), 1) == q) {
          s = substr(s, 2, length(s) - 2)
        }
      }
      return s
    }
    BEGIN { status = "noopen"; block = 0 }
    { sub(/\r$/, "") }
    NR == 1 {
      if ($0 != "---") exit
      status = "unclosed"
      next
    }
    $0 == "---" { status = "ok"; exit }
    block {
      if ($0 ~ /^[ \t]/ || $0 ~ /^[ \t]*$/) {
        line = trim($0)
        if (line != "") description = (description == "" ? line : description " " line)
        next
      }
      block = 0
    }
    /^name:/ {
      has_name = 1
      name = unquote(substr($0, 6))
      next
    }
    /^description:/ {
      has_description = 1
      value = trim(substr($0, 13))
      if (value ~ /^[>|][-+]?$/) {
        block = 1
        description = ""
      } else {
        block = 0
        description = unquote(value)
      }
      next
    }
    END {
      print status
      print has_name + 0
      print name
      print has_description + 0
      print description
      print length(description)
    }
  ' "$1"
}

# check_skill <SKILL.md path> <path relative to root> <skill directory name>
check_skill() {
  local file=$1 rel=$2 dir_name=$3
  local status has_name name has_description description description_len

  {
    IFS= read -r status
    IFS= read -r has_name
    IFS= read -r name
    IFS= read -r has_description
    IFS= read -r description
    IFS= read -r description_len
  } < <(parse_frontmatter "$file")

  case "$status" in
    noopen)
      report "$rel" 'missing frontmatter (line 1 must be "---")'
      return
      ;;
    unclosed)
      report "$rel" 'unclosed frontmatter (no closing "---")'
      return
      ;;
  esac

  if [ "$has_name" != 1 ]; then
    report "$rel" "missing name"
  elif [ -z "$name" ]; then
    report "$rel" "name is empty"
  else
    if [ "${#name}" -gt "$max_name" ]; then
      report "$rel" "name \"$name\" is longer than $max_name characters (${#name})"
    fi
    if ! [[ $name =~ $name_re ]]; then
      report "$rel" "name \"$name\" is invalid (lowercase letters, digits and single hyphens only; no leading or trailing hyphen)"
    fi
    if [ "$name" != "$dir_name" ]; then
      report "$rel" "name \"$name\" does not match directory \"$dir_name\""
    fi
  fi

  if [ "$has_description" != 1 ]; then
    report "$rel" "missing description"
  elif [ -z "$description" ]; then
    report "$rel" "description is empty"
  elif [ "$description_len" -gt "$max_description" ]; then
    report "$rel" "description is longer than $max_description bytes ($description_len)"
  fi
}

for dir in "$root"/skills/*/*/; do
  [ -d "$dir" ] || continue
  dir=${dir%/}
  skill=${dir##*/}
  category_dir=${dir%/*}
  category=${category_dir##*/}
  rel="skills/$category/$skill"
  checked=$((checked + 1))

  if [ ! -f "$dir/SKILL.md" ]; then
    report "$rel" "directory has no SKILL.md"
    continue
  fi
  check_skill "$dir/SKILL.md" "$rel/SKILL.md" "$skill"
done

if [ "$errors" -gt 0 ]; then
  printf 'failed: %s errors in %s skills checked\n' "$errors" "$checked" >&2
  exit 1
fi
printf 'ok: %s skills checked\n' "$checked"
