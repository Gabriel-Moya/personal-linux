#!/bin/bash

set -euo pipefail
trap 'printf "Error on line %s. Installation stopped.\n" "$LINENO" >&2' ERR

# ===============================================
# Personal setup for Fedora Workstation (GNOME) #
# ===============================================

# Usage: sudo bash install.sh [module...]
# Without arguments, every module runs in the order of ALL_MODULES.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ALL_MODULES=(repos packages jetbrains-toolbox docker gnome flameshot discord-badge dotfiles cedilla)

# The module that each one needs. When a module fails, the ones that need it
# are skipped and the others still run.
declare -A NEEDS=(
  [packages]=repos
  [jetbrains-toolbox]=packages
  [docker]=packages
  [gnome]=packages
  [flameshot]=packages
  [discord-badge]=packages
  [dotfiles]=packages
)

if [ "$EUID" -ne 0 ]; then
  echo "Please run this script as root (e.g., using sudo)."
  exit 1
fi

TARGET_USER="${SUDO_USER:-}"
if [[ -z "$TARGET_USER" || "$TARGET_USER" == "root" ]]; then
  echo "Please run this script with sudo from your regular user account."
  exit 1
fi
id "$TARGET_USER" > /dev/null

# shellcheck source=/dev/null
os_id="$(. /etc/os-release && printf '%s' "${ID:-}")"
if [[ "$os_id" != "fedora" ]]; then
  printf 'This setup only supports Fedora (found: %s).\n' "${os_id:-unknown}" >&2
  exit 1
fi

export REPO_DIR TARGET_USER

modules=("$@")
if [[ ${#modules[@]} -eq 0 ]]; then
  modules=("${ALL_MODULES[@]}")
fi

# Check every name first, so a typo stops before anything is installed.
for module in "${modules[@]}"; do
  known=false
  for available in "${ALL_MODULES[@]}"; do
    if [[ "$module" == "$available" ]]; then
      known=true
    fi
  done
  if [[ "$known" == false ]]; then
    printf 'Unknown module: %s. Available modules: %s\n' "$module" "${ALL_MODULES[*]}" >&2
    exit 1
  fi
done

failed=()
skipped=()
# Failed and skipped modules, in the order to run them again.
run_again=()
declare -A not_done=()

for module in "${modules[@]}"; do
  needed="${NEEDS[$module]:-}"
  if [[ -n "$needed" && -n "${not_done[$needed]:-}" ]]; then
    printf '==> %s: skipped, because it needs %s\n' "$module" "$needed"
    skipped+=("$module")
  else
    printf '==> %s\n' "$module"
    if bash "$REPO_DIR/modules/$module.sh"; then
      continue
    fi
    printf 'Module %s failed.\n' "$module" >&2
    failed+=("$module")
  fi
  not_done[$module]=1
  run_again+=("$module")
done

if [[ ${#run_again[@]} -gt 0 ]]; then
  printf 'Installation finished with errors. Failed: %s.' "${failed[*]}" >&2
  if [[ ${#skipped[@]} -gt 0 ]]; then
    printf ' Skipped: %s.' "${skipped[*]}" >&2
  fi
  printf '\nFix the errors above and run them again: sudo bash install.sh %s\n' "${run_again[*]}" >&2
  exit 1
fi

# What only takes effect in a new login, for the modules that ran.
relogin=""
for module in "${modules[@]}"; do
  case "$module" in
    docker) relogin+="${relogin:+, }the Docker group" ;;
    gnome) relogin+="${relogin:+, }the GNOME extensions" ;;
    flameshot) relogin+="${relogin:+, }Flameshot in the background" ;;
  esac
done

if [[ -n "$relogin" ]]; then
  printf 'Installation complete. Log out and log back in to apply: %s.\n' "$relogin"
else
  echo "Installation complete."
fi
