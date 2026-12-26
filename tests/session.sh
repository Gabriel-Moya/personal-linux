#!/bin/bash
# Checks the command that lib/session.sh builds to run something as the desktop
# user. runuser is replaced by a fake that prints its arguments, so nothing
# runs as another user.
# Usage: bash tests/session.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

mkdir "$tmp/bin"
cat > "$tmp/bin/runuser" <<'FAKE'
#!/bin/bash
echo "$*"
FAKE
chmod +x "$tmp/bin/runuser"
PATH="$tmp/bin:$PATH"

# shellcheck source=lib/session.sh
. "$repo_dir/lib/session.sh"

failures=0

# check <description> <expected> <actual>
check() {
  if [[ "$2" == "$3" ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
    failures=$((failures + 1))
  fi
}

has_bus() {
  if user_has_bus; then
    echo true
  else
    echo false
  fi
}

clean_env="env -u DBUS_SESSION_BUS_ADDRESS -u XDG_RUNTIME_DIR"

# The nobody account never logs in, so it has no session.
TARGET_USER=nobody
check "a user without a session has no bus" false "$(has_bus)"
check "without a session, the command only loses root's session variables" \
  "-u nobody -- $clean_env bash script.sh" "$(run_as_user bash script.sh)"
check "--temporary-bus starts a D-Bus session for a user without one" \
  "-u nobody -- $clean_env dbus-run-session -- bash script.sh" "$(run_as_user --temporary-bus bash script.sh)"

runtime_dir="/run/user/$(id -u)"
if [[ -S "$runtime_dir/bus" ]]; then
  TARGET_USER="$(id -un)"
  in_session="-u $TARGET_USER -- $clean_env XDG_RUNTIME_DIR=$runtime_dir DBUS_SESSION_BUS_ADDRESS=unix:path=$runtime_dir/bus bash script.sh"
  check "a user with a session has a bus" true "$(has_bus)"
  check "with a session, the command gets its runtime directory and bus" "$in_session" "$(run_as_user bash script.sh)"
  check "--temporary-bus changes nothing for a user with a session" "$in_session" "$(run_as_user --temporary-bus bash script.sh)"
else
  echo "skipped: the cases with a session need one, and $(id -un) has none here"
fi

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
