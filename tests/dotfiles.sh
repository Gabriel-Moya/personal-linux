#!/bin/bash
# Checks how modules/user/dotfiles.sh gets the dotfiles and runs their
# install.sh. Git clones a fake repository from a temporary directory instead
# of GitHub, and each case uses its own home directory and no session.
# Usage: bash tests/dotfiles.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

# Only the fake install.sh would use Stow, so the module just has to find it.
mkdir "$tmp/bin"
printf '#!/bin/bash\n' > "$tmp/bin/stow"
chmod +x "$tmp/bin/stow"

# Your Git settings are not read. The address of the real repository leads to
# the fake one.
cat > "$tmp/gitconfig" <<CONFIG
[user]
  name = Test
  email = test@example.com
[init]
  defaultBranch = main
[url "$tmp/remote"]
  insteadOf = https://github.com/Gabriel-Moya/dotfiles.git
CONFIG
export GIT_CONFIG_GLOBAL="$tmp/gitconfig" GIT_CONFIG_NOSYSTEM=1

# publish <version>: commits an install.sh that writes its version to the home.
publish() {
  # shellcheck disable=SC2016  # $HOME is for the fake install.sh
  printf '#!/bin/bash\necho "%s" >> "$HOME/installed"\n' "$1" > "$tmp/remote/install.sh"
  git -C "$tmp/remote" add install.sh
  git -C "$tmp/remote" commit -q -m "$1"
}
git init -q "$tmp/remote"
publish v1

failures=0
output=""
status=0
home=""

# Each case has its own home directory, $tmp/<case>.
use_home() {
  home="$tmp/$1"
  mkdir -p "$home"
}

# Keeps the status and the output of the module.
run_module() {
  status=0
  output="$(env -u XDG_RUNTIME_DIR PATH="$tmp/bin:$PATH" HOME="$home" REPO_DIR="$repo_dir" \
    bash "$repo_dir/modules/user/dotfiles.sh" 2>&1)" || status=$?
}

# Prints the versions of install.sh that ran, in order.
installed() {
  if [[ -e "$home/installed" ]]; then
    paste -sd ' ' "$home/installed"
  fi
}

# check <description> <expected> <actual>
check() {
  if [[ "$2" == "$3" ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n  expected: %s\n  actual:   %s\n  output (status %s): %s\n' "$1" "$2" "$3" "$status" "$output" >&2
    failures=$((failures + 1))
  fi
}

use_home new
run_module
check "the dotfiles are cloned and installed" "0 v1" "$status $(installed)"
check "without a session, it asks for a new login" true \
  "$([[ "$output" == *"Log out and log back in to apply the compose rules."* ]] && echo true)"
check "the clone stays in the home directory" "https://github.com/Gabriel-Moya/dotfiles.git" \
  "$(git -C "$home/.dotfiles" config remote.origin.url)"

run_module
check "a second run installs from the same clone" "0 v1 v1" "$status $(installed)"

publish v2
run_module
check "an existing clone is updated before it is installed" "0 v1 v1 v2" "$status $(installed)"

# The next update changes the same file as the local work, so Git refuses it.
echo "# local change" >> "$home/.dotfiles/install.sh"
publish v3
run_module
check "without an update, the module warns and installs what is there" "0 v1 v1 v2 v2 true" \
  "$status $(installed) $([[ "$output" == *"Warning: could not update $home/.dotfiles."* ]] && echo true)"
check "local changes are kept" "# local change" "$(tail -n 1 "$home/.dotfiles/install.sh")"

use_home other
mkdir "$home/.dotfiles"
echo "mine" > "$home/.dotfiles/file"
run_module
check "a folder that is not a clone is an error and stays as it is" "1 mine" \
  "$status $(cat "$home/.dotfiles/file")$(installed)"

use_home failing
git -C "$tmp/remote" switch -q -c failing
printf '#!/bin/bash\nexit 3\n' > "$tmp/remote/install.sh"
git -C "$tmp/remote" commit -q -a -m failing
run_module
check "the module fails when the install.sh of the dotfiles fails" 3 "$status"
git -C "$tmp/remote" switch -q main

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
