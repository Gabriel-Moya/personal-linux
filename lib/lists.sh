#!/bin/bash
# Sourced by modules/packages.sh.

# Prints one package per line from a list file. Comments and blank lines are
# ignored, and a line with several names gives one package for each name.
# Usage: read_list <file>
read_list() {
  local line names
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"
    # A file saved on Windows ends its lines with a carriage return.
    line="${line%$'\r'}"
    read -ra names <<< "$line"
    if [[ ${#names[@]} -gt 0 ]]; then
      printf '%s\n' "${names[@]}"
    fi
  done < "$1"
}
