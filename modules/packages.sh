#!/bin/bash

set -euo pipefail
trap 'printf "%s: error on line %s.\n" "$0" "$LINENO" >&2' ERR

: "${REPO_DIR:?run this module through install.sh}"

# shellcheck source=lib/lists.sh
. "$REPO_DIR/lib/lists.sh"

mapfile -t DNF_PACKAGES < <(read_list "$REPO_DIR/packages/dnf.txt")
mapfile -t FLATPAK_PACKAGES < <(read_list "$REPO_DIR/packages/flatpak.txt")

# Process substitution hides read errors, so an empty list means the file could not be read.
if [[ ${#DNF_PACKAGES[@]} -eq 0 || ${#FLATPAK_PACKAGES[@]} -eq 0 ]]; then
  printf 'Could not read the package lists in %s/packages.\n' "$REPO_DIR" >&2
  exit 1
fi

# The repositories and the Flathub remote come from the repos module.
repos_hint() {
  echo "If a package or the Flathub remote was not found, run the repos module first: sudo bash install.sh repos" >&2
}

# Flatpak Packages
for package in "${FLATPAK_PACKAGES[@]}"; do
  if ! flatpak install -y flathub "$package"; then
    repos_hint
    exit 1
  fi
done

# DNF Packages
if ! dnf --refresh install -y "${DNF_PACKAGES[@]}"; then
  repos_hint
  exit 1
fi
