#!/bin/bash
# Checks the shortcuts and the autostart file that modules/user/flameshot.sh
# saves. Each case runs with its own home directory and D-Bus session, so your
# GNOME settings are not touched.
# Needs the settings schemas from gnome-shell and gnome-settings-daemon.
# Usage: bash tests/flameshot.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf --one-file-system -- "$tmp"' EXIT

failures=0

# A fake "flameshot config --autostart <true|false>". Like Flameshot 14, it does
# nothing when its settings already have that value, even without the file.
mkdir "$tmp/bin"
cat > "$tmp/bin/flameshot" <<'FAKE'
#!/bin/bash
settings="$HOME/.config/flameshot/flameshot.ini"
file="$HOME/.config/autostart/Flameshot.desktop"
[[ "$1 $2" == "config --autostart" ]] || exit 1
mkdir -p "${settings%/*}" "${file%/*}"
saved=false
if [[ -e "$settings" ]]; then
  saved="$(< "$settings")"
fi
if [[ "$3" == "$saved" ]]; then
  exit 0
fi
echo "$3" > "$settings"
if [[ "$3" == true ]]; then
  touch "$file"
else
  rm -f "$file"
fi
FAKE
chmod +x "$tmp/bin/flameshot"
PATH="$tmp/bin:$PATH"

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

run_module() {
  if ! isolated "$1" bash "$repo_dir/modules/user/flameshot.sh" > "$tmp/$1.log" 2>&1; then
    printf 'FAILED: %s: flameshot.sh stopped with an error:\n' "$1" >&2
    cat "$tmp/$1.log" >&2
    exit 1
  fi
}

# check <description> <case> <expected value> <schema[:path]> <key>
check() {
  local description="$1" case_name="$2" expected="$3" saved
  saved="$(isolated "$case_name" gsettings get "$4" "$5")"
  if [[ "$saved" == "$expected" ]]; then
    printf 'ok: %s\n' "$description"
  else
    printf 'FAILED: %s\n  expected: %s\n  saved:    %s\n' "$description" "$expected" "$saved" >&2
    failures=$((failures + 1))
  fi
}

# check_autostart <description> <case>
check_autostart() {
  if [[ -e "$tmp/$2/.config/autostart/Flameshot.desktop" ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n' "$1" >&2
    failures=$((failures + 1))
  fi
}

shell_keys=org.gnome.shell.keybindings
media_keys=org.gnome.settings-daemon.plugins.media-keys
custom_dir=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings
shortcut="$media_keys.custom-keybinding:$custom_dir/flameshot/"

run_module untouched
check "the GNOME screenshot tool gives up Print" untouched "@as []" "$shell_keys" show-screenshot-ui
check "Shift+Print stays with GNOME" untouched "['<Shift>Print']" "$shell_keys" screenshot
check "Alt+Print stays with GNOME" untouched "['<Alt>Print']" "$shell_keys" screenshot-window
check "the Flameshot shortcut is in the list" untouched "['$custom_dir/flameshot/']" "$media_keys" custom-keybindings
check "the Flameshot shortcut uses Print" untouched "'Print'" "$shortcut" binding
check "the Flameshot shortcut opens the capture" untouched \
  "'sh -c -- \"QT_QPA_PLATFORM=wayland flameshot gui\"'" "$shortcut" command
check_autostart "Flameshot starts at login" untouched

isolated customized gsettings set "$shell_keys" show-screenshot-ui "['<Super>s', 'Print', '<Ctrl>Print']"
isolated customized gsettings set "$media_keys" custom-keybindings "['$custom_dir/custom0/']"
run_module customized
check "other shortcuts of the GNOME screenshot tool are kept" customized "['<Super>s', '<Ctrl>Print']" \
  "$shell_keys" show-screenshot-ui
customized_list="['$custom_dir/custom0/', '$custom_dir/flameshot/']"
check "existing custom shortcuts are kept" customized "$customized_list" "$media_keys" custom-keybindings

run_module customized
check "a second run does not add the shortcut again" customized "$customized_list" "$media_keys" custom-keybindings
check_autostart "a second run keeps the autostart file" customized

rm "$tmp/customized/.config/autostart/Flameshot.desktop"
run_module customized
check_autostart "a deleted autostart file is created again" customized

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
