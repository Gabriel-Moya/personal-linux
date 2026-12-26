#!/bin/bash

set -euo pipefail
trap 'printf "%s: error on line %s.\n" "$0" "$LINENO" >&2' ERR

: "${REPO_DIR:?run this module through install.sh}"
: "${TARGET_USER:?run this module through install.sh}"

# shellcheck source=lib/needs.sh
. "$REPO_DIR/lib/needs.sh"
# shellcheck source=lib/session.sh
. "$REPO_DIR/lib/session.sh"

# Persist extension activation and dock settings for the desktop user. A new
# GNOME session may be needed before freshly installed extensions become available.
if user_has_bus; then
  # The desktop's dconf service is used, so the running GNOME session sees the changes.
  echo "Configuring GNOME through the existing D-Bus session for $TARGET_USER."
else
  needs_module packages "dbus-run-session" command -v dbus-run-session
  echo "No user D-Bus found. Saving GNOME settings for the next login."
fi

run_as_user --temporary-bus bash "$REPO_DIR/modules/user/gnome.sh"
