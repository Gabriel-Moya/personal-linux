#!/bin/bash
# Checks which modules install.sh runs, which it skips and what it reports. A
# copy of install.sh runs with fake modules, so nothing is installed.
# install.sh only runs as root, on Fedora. Without root, the test gives it a
# user namespace where it looks like root (unshare -r).
# Usage: bash tests/install-modules.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

# Each fake module prints its name and fails when the name is in FAIL.
mkdir "$tmp/modules"
cp "$repo_dir/install.sh" "$tmp/install.sh"
for module_file in "$repo_dir"/modules/*.sh; do
  name="$(basename "$module_file" .sh)"
  cat > "$tmp/modules/$name.sh" <<FAKE
#!/bin/bash
echo "ran $name"
[[ " \${FAIL:-} " != *" $name "* ]]
FAKE
done

if [[ "$EUID" -eq 0 ]]; then
  as_root=(env SUDO_USER=nobody)
else
  as_root=(unshare -r env "SUDO_USER=$(id -un)")
fi

failures=0
output=""
status=0
ran=""

# install <modules that fail> [install.sh arguments...]
install() {
  local fail="$1"
  shift
  status=0
  output="$(FAIL="$fail" "${as_root[@]}" bash "$tmp/install.sh" "$@" 2>&1)" || status=$?
  ran="$(sed -n 's/^ran //p' <<< "$output" | paste -sd ' ')"
}

# check <description> <expected status> <modules that ran> <expected text> [text that must not appear]
check() {
  local description="$1" expected_status="$2" expected_ran="$3" expected_text="$4" unwanted_text="${5:-}"
  if [[ "$status" -eq "$expected_status" && "$ran" == "$expected_ran" && "$output" == *"$expected_text"* ]] \
    && [[ -z "$unwanted_text" || "$output" != *"$unwanted_text"* ]]; then
    printf 'ok: %s\n' "$description"
  else
    printf 'FAILED: %s\n  status %s, ran: %s\n  output: %s\n' "$description" "$status" "$ran" "$output" >&2
    failures=$((failures + 1))
  fi
}

install ""
check "no names runs every module in order" 0 "repos packages jetbrains-toolbox docker gnome flameshot discord-badge dotfiles cedilla" \
  "Log out and log back in to apply: the Docker group, the GNOME extensions, Flameshot in the background."

install "" cedilla
check "a module that needs no new login does not ask for one" 0 "cedilla" "Installation complete." "Log out"

install "" docker
check "the new login is only for the modules that ran" 0 "docker" "to apply: the Docker group." "GNOME"

install "" gnome typo
check "an unknown name stops before any module runs" 1 "" "Unknown module: typo"

install "gnome"
check "a failure does not stop the modules that do not need it" 1 \
  "repos packages jetbrains-toolbox docker gnome flameshot discord-badge dotfiles cedilla" \
  "Failed: gnome." "Installation complete"
check "the summary shows how to run the failed module again" 1 \
  "repos packages jetbrains-toolbox docker gnome flameshot discord-badge dotfiles cedilla" \
  "sudo bash install.sh gnome" "Skipped"

install "repos"
check "the modules that need a failed one are skipped" 1 "repos cedilla" \
  "Failed: repos. Skipped: packages jetbrains-toolbox docker gnome flameshot discord-badge dotfiles."
check "the summary lists failed and skipped modules in order" 1 "repos cedilla" \
  "sudo bash install.sh repos packages jetbrains-toolbox docker gnome flameshot discord-badge dotfiles"

install "docker" docker gnome
check "a module is not skipped for one it does not need" 1 "docker gnome" "Failed: docker." "Skipped"

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
