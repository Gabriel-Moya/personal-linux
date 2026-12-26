#!/bin/bash
# Runs as the desktop user inside their D-Bus session; started by modules/flameshot.sh.

set -euo pipefail
trap 'printf "Flameshot: error on line %s.\n" "$LINENO" >&2' ERR

: "${REPO_DIR:?run this module through install.sh}"

# shellcheck source=lib/needs.sh
. "$REPO_DIR/lib/needs.sh"

# Without Flameshot, the Print key would do nothing.
needs_module packages "Flameshot" command -v flameshot

# GNOME's own screenshot tool gives up the Print key only. The system menu
# opens it without this shortcut, and Shift+Print and Alt+Print are other keys.
# This comes first, because GNOME refuses a custom shortcut on a key in use.
native="$(gsettings get org.gnome.shell.keybindings show-screenshot-ui)"
if [[ "$native" == *"'Print'"* ]]; then
  # Remove this exact quoted key at the start, middle or end of the list.
  native="${native//"'Print', "/}"
  native="${native//", 'Print'"/}"
  native="${native//"'Print'"/}"
  gsettings set org.gnome.shell.keybindings show-screenshot-ui "$native"
fi

media_keys=org.gnome.settings-daemon.plugins.media-keys
shortcut_path=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/flameshot/
shortcut="$media_keys.custom-keybinding:$shortcut_path"
# On Wayland, "flameshot gui" alone may fail to capture the screen when a GNOME
# shortcut starts it. See https://flameshot.org/docs/guide/wayland-help/
shortcut_command='sh -c -- "QT_QPA_PLATFORM=wayland flameshot gui"'

gsettings set "$shortcut" name 'Flameshot'
gsettings set "$shortcut" command "$shortcut_command"
gsettings set "$shortcut" binding 'Print'

# Add the shortcut to the list last, when it is complete. Its own path keeps
# the other custom shortcuts and lets the module run again without a duplicate.
custom="$(gsettings get "$media_keys" custom-keybindings)"
if [[ "$custom" != *"'$shortcut_path'"* ]]; then
  # gsettings prints an empty string array as "@as []".
  if [[ "$custom" == "@as []" || "$custom" == "[]" ]]; then
    custom="['$shortcut_path']"
  else
    custom="${custom%]}, '$shortcut_path']"
  fi
  gsettings set "$media_keys" custom-keybindings "$custom"
fi

# Start Flameshot in the background at login. Its own command creates the
# autostart file and also turns on the option in Flameshot's settings.
autostart_file="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/Flameshot.desktop"
flameshot config --autostart true
if [[ ! -e "$autostart_file" ]]; then
  # When the option is already on, Flameshot does not create a missing file.
  flameshot config --autostart false
  flameshot config --autostart true
fi

# Read back from new gsettings processes: a successful command alone does not
# guarantee the preferences were saved for this user.
native="$(gsettings get org.gnome.shell.keybindings show-screenshot-ui)"
custom="$(gsettings get "$media_keys" custom-keybindings)"
saved_binding="$(gsettings get "$shortcut" binding)"
saved_command="$(gsettings get "$shortcut" command)"
printf 'Saved shortcuts of the GNOME screenshot tool: %s\n' "$native"
printf 'Saved custom shortcuts: %s\n' "$custom"
printf 'Saved Flameshot shortcut: %s runs %s\n' "$saved_binding" "$saved_command"
if [[ "$native" == *"'Print'"* ]]; then
  echo "Flameshot: the Print key is still assigned to the GNOME screenshot tool." >&2
  exit 1
fi
if [[ "$custom" != *"'$shortcut_path'"* || "$saved_binding" != "'Print'" || "$saved_command" != "'$shortcut_command'" ]]; then
  echo "Flameshot: the Print shortcut was not saved correctly." >&2
  exit 1
fi
if [[ ! -e "$autostart_file" ]]; then
  printf 'Flameshot: %s was not created, so it will not start at login.\n' "$autostart_file" >&2
  exit 1
fi
printf 'Flameshot starts at login: %s\n' "$autostart_file"
