#!/bin/bash
# Sourced by the modules that use something another module installs.

# Stops with the name of the module to run when the check command fails.
# Usage: needs_module <module> <what is missing> <check command...>
needs_module() {
  local module="$1" what="$2"
  shift 2
  if ! "$@" > /dev/null 2>&1; then
    printf '%s was not found. Run the %s module first: sudo bash install.sh %s\n' "$what" "$module" "$module" >&2
    exit 1
  fi
}
