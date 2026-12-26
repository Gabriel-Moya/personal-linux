#!/bin/bash
# Checks what modules/user/cedilla.sh writes to ~/.XCompose. Each case uses its
# own home directory and no session, so your file and IBus are not touched.
# Usage: bash tests/cedilla.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

failures=0

include_lines='# Load the default compose sequences for the current locale.
include "%L"'
cedilla_lines="# Cedilla on the US international layout: ' + c = ç
<dead_acute> <c> : \"ç\" ccedilla
<dead_acute> <C> : \"Ç\" Ccedilla"

# Each case has its own home directory, $tmp/<case>.
home_of() {
  mkdir -p "$tmp/$1"
  printf '%s' "$tmp/$1"
}

run_module() {
  local home
  home="$(home_of "$1")"
  if ! env -i PATH="$PATH" HOME="$home" LC_ALL=C.UTF-8 bash "$repo_dir/modules/user/cedilla.sh" > "$tmp/$1.log" 2>&1; then
    printf 'FAILED: %s: cedilla.sh stopped with an error:\n' "$1" >&2
    cat "$tmp/$1.log" >&2
    exit 1
  fi
}

# check <description> <expected> <actual>
check() {
  if [[ "$2" == "$3" ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n--- expected\n%s\n--- actual\n%s\n' "$1" "$2" "$3" >&2
    failures=$((failures + 1))
  fi
}

run_module new
check "a new file gets the include line and both rules" \
  "$include_lines"$'\n\n'"$cedilla_lines" "$(< "$tmp/new/.XCompose")"

run_module new
check "a second run changes nothing" \
  "$include_lines"$'\n\n'"$cedilla_lines" "$(< "$tmp/new/.XCompose")"

own_rule='<Multi_key> <minus> <greater> : "→"'
printf '%s\n' "$own_rule" > "$(home_of existing)/.XCompose"
run_module existing
check "an existing file keeps its rules, after the include line" \
  "$include_lines"$'\n\n'"$own_rule"$'\n\n'"$cedilla_lines" "$(< "$tmp/existing/.XCompose")"

# The last definition of a sequence wins, so this one hides the cedilla.
other_rule='<dead_acute> <c> : "ć" cacute'
printf '%s\n' "$include_lines" "" "$cedilla_lines" "$other_rule" > "$(home_of overridden)/.XCompose"
run_module overridden
check "a rule that lost to a later definition is added again at the end" \
  "$other_rule"$'\n\n'"# Cedilla on the US international layout: ' + c = ç"$'\n''<dead_acute> <c> : "ç" ccedilla' \
  "$(tail -n 4 "$tmp/overridden/.XCompose")"
check "a rule that still wins is not repeated" 1 "$(grep -c '<dead_acute> <C>' "$tmp/overridden/.XCompose")"

printf 'include "%%L"' > "$(home_of unfinished)/.XCompose"
run_module unfinished
check "a last line without a newline is not joined to the first rule" \
  'include "%L"'$'\n\n'"$cedilla_lines" "$(< "$tmp/unfinished/.XCompose")"

mkdir -p "$(home_of linked)/dotfiles"
printf '%s\n' "$own_rule" > "$tmp/linked/dotfiles/XCompose"
ln -s dotfiles/XCompose "$tmp/linked/.XCompose"
run_module linked
check "a symlinked file stays a symlink" dotfiles/XCompose "$(readlink "$tmp/linked/.XCompose")"
check "the rules go to the file the symlink points to" \
  "$include_lines"$'\n\n'"$own_rule"$'\n\n'"$cedilla_lines" "$(< "$tmp/linked/dotfiles/XCompose")"

mkdir -p "$(home_of shadowed)/.config/gtk-4.0"
touch "$tmp/shadowed/.config/gtk-4.0/Compose"
run_module shadowed
check "a compose file that may be read first gives a warning" 1 \
  "$(grep -c "Warning: $tmp/shadowed/.config/gtk-4.0/Compose exists" "$tmp/shadowed.log")"

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
