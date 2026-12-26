#!/bin/bash

# Downloads this repository and runs install.sh. Run it from your regular user
# account, without sudo (it asks for your password when needed):
# bash -c "$(curl -fsSL https://raw.githubusercontent.com/Gabriel-Moya/personal-linux/refs/heads/master/boot.sh)"
#
# To run only some modules, put _ before their names:
# bash -c "$(curl -fsSL https://raw.githubusercontent.com/Gabriel-Moya/personal-linux/refs/heads/master/boot.sh)" _ gnome
#
# To test another branch, use it both in the URL and in REF. REF chooses what
# is downloaded, and it can also be a tag or a commit:
# REF=my-branch bash -c "$(curl -fsSL https://raw.githubusercontent.com/Gabriel-Moya/personal-linux/refs/heads/my-branch/boot.sh)"

set -euo pipefail

# Everything runs inside main, so bash reads the whole file before starting.
main() {
  if [ "$EUID" -eq 0 ]; then
    echo "Run without sudo; the script asks for it when needed." >&2
    exit 1
  fi

  # With bash -c, the first word after the script becomes $0, not an argument. A
  # module name there would be ignored, and every module would run instead.
  if [[ -n "${BASH_EXECUTION_STRING:-}" ]]; then
    case "${0##*/}" in
      bash | sh | _ | --) ;;
      *)
        printf 'Put _ before the module names: %s _' "bash -c \"\$(curl ...)\"" >&2
        printf ' %s' "$0" "$@" >&2
        printf '\n' >&2
        exit 1
        ;;
    esac
  fi

  local ref="${REF:-master}"
  # Global on purpose: the EXIT trap runs after main has returned.
  work_dir="$(mktemp -d)"
  trap 'rm -rf -- "$work_dir"' EXIT

  if ! command -v tar > /dev/null; then
    sudo dnf install -y tar
  fi

  curl -fsSL --retry 3 "https://github.com/Gabriel-Moya/personal-linux/archive/$ref.tar.gz" \
    | tar -xz -C "$work_dir" --strip-components=1

  sudo bash "$work_dir/install.sh" "$@"
}

main "$@"
