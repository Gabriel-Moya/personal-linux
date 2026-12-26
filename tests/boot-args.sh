#!/bin/bash
# Checks what boot.sh downloads and which modules it asks install.sh to run.
# curl and sudo are replaced by fakes, so nothing is downloaded or installed.
# Usage: bash tests/boot-args.sh (without sudo)

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

mkdir -p "$tmp/bin" "$tmp/repo"
touch "$tmp/repo/install.sh"
tar -czf "$tmp/repo.tar.gz" -C "$tmp" repo

# The URL is the last argument that curl gets.
cat > "$tmp/bin/curl" <<FAKE
#!/bin/bash
printf '%s\n' "\${@: -1}" > "$tmp/url"
cat "$tmp/repo.tar.gz"
FAKE
# Called as: sudo bash <work_dir>/install.sh [module...]
cat > "$tmp/bin/sudo" <<'FAKE'
#!/bin/bash
echo "install.sh modules: [${*:3}]"
FAKE
chmod +x "$tmp/bin/curl" "$tmp/bin/sudo"

failures=0
boot="$(< "$repo_dir/boot.sh")"

# check <description> <expected status> <expected text> <command...>
check() {
  local description="$1" expected_status="$2" expected_text="$3" output status=0
  shift 3
  output="$(PATH="$tmp/bin:$PATH" TMPDIR="$tmp" "$@" 2>&1)" || status=$?
  if [[ "$status" -eq "$expected_status" && "$output" == *"$expected_text"* ]]; then
    printf 'ok: %s\n' "$description"
  else
    printf 'FAILED: %s\n  status %s, output: %s\n' "$description" "$status" "$output" >&2
    failures=$((failures + 1))
  fi
}

# check_download <description> <expected end of the URL of the last download>
check_download() {
  local url
  url="$(< "$tmp/url")"
  if [[ "$url" == *"$2" ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n  downloaded: %s\n' "$1" "$url" >&2
    failures=$((failures + 1))
  fi
}

check "no names runs every module" 0 "modules: []" bash -c "$boot"
check_download "master is downloaded by default" "/archive/master.tar.gz"
check "REF does not change the modules" 0 "modules: []" env REF=v1.0 bash -c "$boot"
check_download "REF can be a tag or a commit" "/archive/v1.0.tar.gz"
check "names after _" 0 "modules: [gnome docker]" bash -c "$boot" _ gnome docker
check "names after --" 0 "modules: [gnome]" bash -c "$boot" -- gnome
check "names to a local boot.sh" 0 "modules: [gnome]" bash "$repo_dir/boot.sh" gnome
check "one name without _ is rejected" 1 "_ gnome" bash -c "$boot" gnome
check "two names without _ are rejected" 1 "_ gnome docker" bash -c "$boot" gnome docker

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
