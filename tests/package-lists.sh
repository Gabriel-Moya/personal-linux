#!/bin/bash
# Checks how lib/lists.sh reads a package list.
# Usage: bash tests/package-lists.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

# shellcheck source=lib/lists.sh
. "$repo_dir/lib/lists.sh"

failures=0

# check <description> <file content, with printf escapes> <expected packages, joined by commas>
check() {
  local description="$1" content="$2" expected="$3" actual
  printf '%b' "$content" > "$tmp/list.txt"
  actual="$(read_list "$tmp/list.txt" | paste -sd ',')"
  if [[ "$actual" == "$expected" ]]; then
    printf 'ok: %s\n' "$description"
  else
    printf 'FAILED: %s\n  expected: %s\n  actual:   %s\n' "$description" "$expected" "$actual" >&2
    failures=$((failures + 1))
  fi
}

check "one package per line" 'foo\nbar\n' "foo,bar"
check "comments and blank lines are ignored" '# tools\nfoo\n\n   \nbar # the bar\n' "foo,bar"
check "spaces around a name are removed" '  foo\t\n' "foo"
check "two names on a line are two packages" 'foo bar\n' "foo,bar"
check "Windows line endings are accepted" 'foo\r\n\r\nbar # the bar\r\n' "foo,bar"
check "a last line without a newline is read" 'foo\nbar' "foo,bar"
check "a list with only comments is empty" '# nothing yet\n' ""

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
