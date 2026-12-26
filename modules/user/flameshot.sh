#!/bin/bash
# Runs as the desktop user inside their D-Bus session; started by modules/flameshot.sh.

set -euo pipefail
trap 'printf "Flameshot: error on line %s.\n" "$LINENO" >&2' ERR

# GNOME's own screenshot tool gives up the Print key only. The system menu
# opens it without this shortcut, and Shift+Print and Alt+Print are other keys.
native="$(gsettings get org.gnome.shell.keybindings show-screenshot-ui)"
if [[ "$native" == *"'Print'"* ]]; then
  # Remove this exact quoted key at the start, middle or end of the list.
  native="${native//"'Print', "/}"
  native="${native//", 'Print'"/}"
  native="${native//"'Print'"/}"
  gsettings set org.gnome.shell.keybindings show-screenshot-ui "$native"
fi

# Read back from a new gsettings process: a successful command alone does not
# guarantee the preference was saved for this user.
native="$(gsettings get org.gnome.shell.keybindings show-screenshot-ui)"
printf 'Saved shortcuts of the GNOME screenshot tool: %s\n' "$native"
if [[ "$native" == *"'Print'"* ]]; then
  echo "Flameshot: the Print key is still assigned to the GNOME screenshot tool." >&2
  exit 1
fi
