#!/bin/bash
# Checks the apps that modules/user/gnome.sh pins. Each case runs with its own
# home directory and D-Bus session, so your GNOME settings are not touched.
# Needs the packages from packages/dnf.txt (Dash to Dock and dbus-daemon).
# Usage: bash tests/gnome-favorites.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf --one-file-system -- "$tmp"' EXIT

failures=0
default_list="['org.gnome.Ptyxis.desktop', 'org.gnome.Nautilus.desktop', 'brave-browser.desktop', 'google-chrome.desktop', 'org.mozilla.firefox.desktop', 'com.microsoft.VSCode.desktop', 'com.discordapp.Discord.desktop', 'md.obsidian.Obsidian.desktop']"

# Runs a command in an isolated session that uses $tmp/<case> as home. Without
# GIO_USE_VFS=local, gsettings starts gvfs, which mounts a folder in that home
# and keeps running after the session ends.
isolated() {
  local home="$tmp/$1"
  shift
  mkdir -p "$home/run"
  chmod 700 "$home/run"
  env -i PATH="$PATH" HOME="$home" XDG_RUNTIME_DIR="$home/run" LC_ALL=C.UTF-8 GIO_USE_VFS=local \
    REPO_DIR="$repo_dir" \
    dbus-run-session -- "$@"
}

pin() {
  isolated "$1" gsettings set org.gnome.shell favorite-apps "$2"
}

run_module() {
  if ! isolated "$1" bash "$repo_dir/modules/user/gnome.sh" > "$tmp/$1.log" 2>&1; then
    printf 'FAILED: %s: gnome.sh stopped with an error:\n' "$1" >&2
    cat "$tmp/$1.log" >&2
    exit 1
  fi
}

report() {
  if [[ "$2" == true ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n' "$1" >&2
    failures=$((failures + 1))
  fi
}

check_pinned() {
  local description="$1" case_name="$2" expected="$3" saved result=true
  saved="$(isolated "$case_name" gsettings get org.gnome.shell favorite-apps)"
  if [[ "$saved" != "$expected" ]]; then
    printf '  expected: %s\n  saved:    %s\n' "$expected" "$saved" >&2
    result=false
  fi
  report "$description" "$result"
}

# check_warning <description> <case> <desktop ID> <true if a warning is expected>
check_warning() {
  local warned=false result=false
  if grep -qF "Warning: $3 is pinned" "$tmp/$2.log"; then
    warned=true
  fi
  if [[ "$warned" == "$4" ]]; then
    result=true
  fi
  report "$1" "$result"
}

run_module untouched
check_pinned "default favorites are replaced by the full list" untouched "$default_list"

pin emptied "[]"
run_module emptied
check_pinned "an emptied list gets the full list" emptied "$default_list"

# One app from the list, out of order, between two others.
pin customized "['mine.desktop', 'google-chrome.desktop', 'gone.desktop']"
mkdir -p "$tmp/customized/.local/share/applications"
touch "$tmp/customized/.local/share/applications/mine.desktop"
run_module customized
customized_list="['mine.desktop', 'google-chrome.desktop', 'gone.desktop', 'org.gnome.Ptyxis.desktop', 'org.gnome.Nautilus.desktop', 'brave-browser.desktop', 'org.mozilla.firefox.desktop', 'com.microsoft.VSCode.desktop', 'com.discordapp.Discord.desktop', 'md.obsidian.Obsidian.desktop']"
check_pinned "existing apps stay first and missing ones are added" customized "$customized_list"
check_warning "an app that is not installed gives a warning" customized gone.desktop true
check_warning "an installed app gives no warning" customized mine.desktop false

run_module customized
check_pinned "a second run changes nothing" customized "$customized_list"

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
