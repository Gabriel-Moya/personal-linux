#!/bin/bash
# Sourced by the modules that run a script from modules/user as the desktop
# user. They set TARGET_USER before using these functions.

# True when the desktop user has a running D-Bus session.
user_has_bus() {
  [[ -S "/run/user/$(id -u "$TARGET_USER")/bus" ]]
}

# Runs a command as the desktop user, in their session when there is one, so
# gsettings, systemctl --user and ibus reach the running desktop.
# With --temporary-bus, a user without a session gets a D-Bus session that
# lasts for the command, which is enough to save settings for the next login.
# Usage: run_as_user [--temporary-bus] <command...>
run_as_user() {
  local temporary_bus=false runtime_dir session
  if [[ "${1:-}" == "--temporary-bus" ]]; then
    temporary_bus=true
    shift
  fi

  runtime_dir="/run/user/$(id -u "$TARGET_USER")"
  session=(env -u DBUS_SESSION_BUS_ADDRESS -u XDG_RUNTIME_DIR)
  if [[ -d "$runtime_dir" ]]; then
    session+=("XDG_RUNTIME_DIR=$runtime_dir")
  fi
  if [[ -S "$runtime_dir/bus" ]]; then
    session+=("DBUS_SESSION_BUS_ADDRESS=unix:path=$runtime_dir/bus")
  elif [[ "$temporary_bus" == true ]]; then
    session+=(dbus-run-session --)
  fi

  runuser -u "$TARGET_USER" -- "${session[@]}" "$@"
}
