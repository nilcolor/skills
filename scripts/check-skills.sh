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

# escape_data <string>: GitHub workflow-command encoding for a message.
escape_data() {
  local s=${1//[%]/%25}
  s=${s//$'\r'/%0D}
  s=${s//$'\n'/%0A}
  printf '%s' "$s"
}

# escape_property <string>: GitHub workflow-command encoding for a property value.
escape_property() {
  local s
  s=$(escape_data "$1")
  s=${s//:/%3A}
  s=${s//,/%2C}
  printf '%s' "$s"
}

# report <path> <message>
report() {
  printf '%s: %s\n' "$1" "$2" >&2
  if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
    printf '::error file=%s::%s\n' "$(escape_property "$1")" "$(escape_data "$2")"
  fi
  errors=$((errors + 1))
}

# Prints six lines: status (ok|noopen|unclosed), has_name, name, has_description,
# description, description length in bytes.
# A top-level value may continue on indented or blank lines up to the next
# column-0 line (plain, quoted and block scalars); continuation lines are
# trimmed and joined with single spaces.
parse_frontmatter() {
  awk '
    function trim(s) {
      sub(/^[ \t]+/, "", s)
      sub(/[ \t]+$/, "", s)
      return s
    }
    # Drops a trailing " # comment": after the closing quote of a quoted
    # value, or after whitespace in a plain one.
    function strip_comment(s,    q, p, i) {
      s = trim(s)
      q = substr(s, 1, 1)
      if (q == "\"" || q == "\047") {
        p = 0
        for (i = length(s); i > 1; i--) {
          if (substr(s, i, 1) == q) { p = i; break }
        }
        if (p && substr(s, p + 1) ~ /^[ \t]*(#.*)?$/) s = substr(s, 1, p)
        return s
      }
      if (s ~ /^#/) return ""
      sub(/[ \t]+#.*$/, "", s)
      return s
    }
    function unquote(s,    q) {
      s = trim(s)
      if (length(s) >= 2) {
        q = substr(s, 1, 1)
        if ((q == "\"" || q == "\047") && substr(s, length(s), 1) == q) {
          s = substr(s, 2, length(s) - 2)
        }
      }
      return s
    }
    # Stores the value collected for the current key.
    function finish(    v) {
      if (key == "") return
      v = block ? raw : unquote(strip_comment(raw))
      if (key == "name") name = v
      else description = v
      key = ""
      block = 0
    }
    BEGIN { status = "noopen"; key = ""; block = 0 }
    { sub(/\r$/, "") }
    NR == 1 {
      if ($0 != "---") exit
      status = "unclosed"
      next
    }
    $0 == "---" { status = "ok"; exit }
    /^[ \t]/ || /^$/ {
      if (key != "") {
        line = trim($0)
        if (line != "") raw = (raw == "" ? line : raw " " line)
      }
      next
    }
    { finish() }
    /^name:/ {
      has_name = 1
      key = "name"
      raw = substr($0, 6)
      next
    }
    /^description:/ {
      has_description = 1
      key = "description"
      raw = substr($0, 13)
      if (strip_comment(raw) ~ /^[>|][-+]?$/) {
        block = 1
        raw = ""
      }
      next
    }
    END {
      finish()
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
