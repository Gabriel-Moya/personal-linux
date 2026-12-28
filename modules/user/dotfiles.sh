#!/bin/bash
# Runs as the desktop user; started by modules/dotfiles.sh.
# Clones or updates the dotfiles repository and runs its install.sh.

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
  # This never discards local work: with --ff-only, Git stops when there are
  # changes or commits that the update would touch.
  if ! git -C "$dotfiles_dir" pull --ff-only; then
    printf 'Warning: could not update %s. Installing the dotfiles as they are there.\n' "$dotfiles_dir" >&2
  fi
elif [[ -e "$dotfiles_dir" || -L "$dotfiles_dir" ]]; then
  printf 'Dotfiles: %s already exists and is not a Git repository. Please review it before retrying.\n' "$dotfiles_dir" >&2
  exit 1
else
  # GitHub asks for a password when it cannot find a repository. Fail instead.
  GIT_TERMINAL_PROMPT=0 git clone "$repo_url" "$dotfiles_dir"
fi

bash "$dotfiles_dir/install.sh"

# IBus loads ~/.XCompose when it starts. Without a user session to restart it
# in, the change applies at the next login.
if [[ -S "${XDG_RUNTIME_DIR:-}/bus" ]] && command -v ibus > /dev/null && ibus restart > /dev/null 2>&1; then
  echo "IBus restarted. Apps that do not use IBus apply the compose rules when reopened."
else
  echo "Could not restart IBus from here. Log out and log back in to apply the compose rules."
fi
