#!/bin/bash
# Sourced by modules/packages.sh.

# Prints one package per line, ignoring comments, blank lines and stray whitespace.
# Usage: read_list <file>
read_list() {
  local line
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"
    line="${line//[[:space:]]/}"
    if [[ -n "$line" ]]; then
      printf '%s\n' "$line"
    fi
  done < "$1"
}
