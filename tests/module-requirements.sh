#!/bin/bash
# Checks what a module says when something that another module installs is
# missing. systemctl and usermod are replaced by fakes, so nothing changes.
# Usage: bash tests/module-requirements.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

# The fakes write each call to the log. systemctl only finds docker.service
# when DOCKER_INSTALLED is set.
mkdir "$tmp/bin"
cat > "$tmp/bin/systemctl" <<FAKE
#!/bin/bash
echo "systemctl \$*" >> "$tmp/calls.log"
[[ "\$1" != cat || -n "\${DOCKER_INSTALLED:-}" ]]
FAKE
cat > "$tmp/bin/usermod" <<FAKE
#!/bin/bash
echo "usermod \$*" >> "$tmp/calls.log"
FAKE
chmod +x "$tmp/bin/systemctl" "$tmp/bin/usermod"

failures=0
output=""
status=0
calls=""

# run <command...>: keeps the status, the output and the calls to the fakes.
run() {
  : > "$tmp/calls.log"
  status=0
  output="$(PATH="$tmp/bin:$PATH" REPO_DIR="$repo_dir" TARGET_USER=someone "$@" 2>&1)" || status=$?
  calls="$(< "$tmp/calls.log")"
}

# check <description> <true when the case passed>
check() {
  if [[ "$2" == true ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n  status %s, output: %s\n  calls: %s\n' "$1" "$status" "$output" "$calls" >&2
    failures=$((failures + 1))
  fi
}

passed() {
  if "$@"; then
    echo true
  else
    echo false
  fi
}

# shellcheck disable=SC2016  # $1 is for the bash that runs the command
needs='. "$REPO_DIR/lib/needs.sh"; needs_module packages "The thing" "$1"; echo continued'

run bash -c "$needs" _ true
found() { [[ "$status" -eq 0 && "$output" == "continued" ]]; }
check "a module continues when what it needs is there" "$(passed found)"

run bash -c "$needs" _ false
missing() {
  [[ "$status" -eq 1 && "$output" == "The thing was not found. Run the packages module first: sudo bash install.sh packages" ]]
}
check "a module stops and names the module to run when something is missing" "$(passed missing)"

run bash "$repo_dir/modules/docker.sh"
docker_missing() {
  [[ "$status" -eq 1 && "$output" == *"Docker was not found. Run the packages module first"* \
    && "$calls" == "systemctl cat docker.service" ]]
}
check "docker changes nothing without Docker and points to packages" "$(passed docker_missing)"

DOCKER_INSTALLED=1 run bash "$repo_dir/modules/docker.sh"
docker_found() {
  [[ "$status" -eq 0 && "$calls" == *"systemctl enable --now docker"* && "$calls" == *"usermod -aG docker someone"* ]]
}
check "docker is enabled and the user joins its group when Docker is there" "$(passed docker_found)"

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
