#!/bin/bash

set -euo pipefail
trap 'printf "%s: error on line %s.\n" "$0" "$LINENO" >&2' ERR

: "${REPO_DIR:?run this module through install.sh}"
: "${TARGET_USER:?run this module through install.sh}"

# shellcheck source=lib/needs.sh
. "$REPO_DIR/lib/needs.sh"
# shellcheck source=lib/session.sh
. "$REPO_DIR/lib/session.sh"

# In the desktop user's session, the shortcut works right away. Without a
# session, it is saved for the next login.
if ! user_has_bus; then
  needs_module packages "dbus-run-session" command -v dbus-run-session
  echo "No user D-Bus found. Saving the Flameshot shortcut for the next login."
fi

run_as_user --temporary-bus bash "$REPO_DIR/modules/user/flameshot.sh"
