#!/bin/bash

set -euo pipefail
trap 'printf "%s: error on line %s.\n" "$0" "$LINENO" >&2' ERR

: "${REPO_DIR:?run this module through install.sh}"
: "${TARGET_USER:?run this module through install.sh}"

# shellcheck source=lib/session.sh
. "$REPO_DIR/lib/session.sh"

# In the desktop user's session, IBus can be restarted right away. Without a
# session, the change applies at the next login.
run_as_user bash "$REPO_DIR/modules/user/dotfiles.sh"
