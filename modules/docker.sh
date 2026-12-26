#!/bin/bash

set -euo pipefail
trap 'printf "%s: error on line %s.\n" "$0" "$LINENO" >&2' ERR

: "${REPO_DIR:?run this module through install.sh}"
: "${TARGET_USER:?run this module through install.sh}"

# shellcheck source=lib/needs.sh
. "$REPO_DIR/lib/needs.sh"

needs_module packages "Docker" systemctl cat docker.service

# Configure Docker to start on boot and add the current user to the docker group
systemctl enable --now docker

usermod -aG docker "$TARGET_USER"
