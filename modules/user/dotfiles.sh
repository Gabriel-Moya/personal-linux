#!/bin/bash
# Runs as the desktop user; started by modules/dotfiles.sh.
# Clones the dotfiles repository and runs its install.sh.

set -euo pipefail
trap 'printf "Dotfiles: error on line %s.\n" "$LINENO" >&2' ERR

: "${REPO_DIR:?run this module through install.sh}"

# shellcheck source=lib/needs.sh
. "$REPO_DIR/lib/needs.sh"

needs_module packages "Git" command -v git
needs_module packages "GNU Stow" command -v stow

repo_url="https://github.com/Gabriel-Moya/dotfiles.git"
# The files in the home directory are links to this folder, so it has to stay.
# boot.sh deletes its own download at the end.
dotfiles_dir="$HOME/.dotfiles"

if [[ -e "$dotfiles_dir/.git" ]]; then
  printf 'Using the dotfiles that are already in %s.\n' "$dotfiles_dir"
elif [[ -e "$dotfiles_dir" || -L "$dotfiles_dir" ]]; then
  printf 'Dotfiles: %s already exists and is not a Git repository. Please review it before retrying.\n' "$dotfiles_dir" >&2
  exit 1
else
  # GitHub asks for a password when it cannot find a repository. Fail instead.
  GIT_TERMINAL_PROMPT=0 git clone "$repo_url" "$dotfiles_dir"
fi

bash "$dotfiles_dir/install.sh"
