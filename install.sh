#!/usr/bin/env bash
# Copyright (c) 2026 Manicode Worldwide, Inc. Proprietary and confidential.

# Installs forge in the repo it runs from; see README.md.
#
#   curl -fsSL https://raw.githubusercontent.com/manicode/install/main/install.sh | bash
#
# It downloads the forge command from the latest release on
# manicode/forge-cli. The repo setup and the prompts are the installed
# forge command's `install`.

set -euo pipefail

# Each step's result, printed the way cli/step-result.js prints them: a tag,
# then the first line, then any further lines indented to line up with its
# text. [DONE] in green and [NOTE] in blue on stdout, [FAILED] in red on
# stderr, colored only on a terminal without NO_COLOR.
print_step() {
  local label="$1" color="$2" fd="$3" shown="$1" line
  shift 3
  if [ -t "$fd" ] && [ -z "${NO_COLOR:-}" ]; then
    shown="\033[${color}m${label}\033[0m"
  fi
  printf '%b %s\n' "$shown" "$1"
  shift
  for line in "$@"; do
    printf '%*s%s\n' $((${#label} + 1)) '' "$line"
  done
}

done_step() {
  print_step "[DONE]" 32 1 "$@"
}

failed_step() {
  print_step "[FAILED]" 31 2 "$@" >&2
}

# Set apart by blank lines, so it doesn't run into the API key prompt.
note_step() {
  printf '\n'
  print_step "[NOTE]" 34 1 "$@"
  printf '\n'
}

fail() {
  failed_step "$@"
  exit 1
}

[ -e .git ] || fail "Run this from the root of the git repo adopting forge."
command -v node >/dev/null 2>&1 || fail "Forge needs Node.js." "Install it from https://nodejs.org, then run the install again."

# The forge command goes where Claude Code's own installer puts claude. A
# forge without the marker on its third line belongs to another tool and is
# left alone. The rest of the install runs the command, so it stops when the
# command isn't installed.
CLI_DIR="$HOME/.local/bin"
CLI_PATH="$CLI_DIR/forge"
CLI_MARKER="// Installed by the Manicode forge installer."

# The release files: `forge` and the `checksums.txt` it's checked against.
# FORGE_CLI_DOWNLOAD_URL points at another folder of them, as the tests and
# verify-install do. The download lands next to ~/.local/bin/forge so the
# move over it is atomic, and is removed however the install ends.
CLI_DOWNLOAD_URL="${FORGE_CLI_DOWNLOAD_URL:-https://github.com/manicode/forge-cli/releases/latest/download}"
CLI_DOWNLOAD_DIR="$CLI_DIR/.forge-download-$$"
trap 'rm -rf "$CLI_DOWNLOAD_DIR"' EXIT

download_cli() {
  curl -fsL -o "$CLI_DOWNLOAD_DIR/forge" "$CLI_DOWNLOAD_URL/forge" &&
    curl -fsL -o "$CLI_DOWNLOAD_DIR/checksums.txt" "$CLI_DOWNLOAD_URL/checksums.txt"
}

# Linux has sha256sum; macOS has shasum.
check_cli() {
  (
    cd "$CLI_DOWNLOAD_DIR" &&
      if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -c --status checksums.txt
      else
        shasum -a 256 -c -s checksums.txt
      fi
  )
}

install_cli() {
  if [ -e "$CLI_PATH" ] && ! sed -n 3p "$CLI_PATH" 2>/dev/null | grep -qxF "$CLI_MARKER"; then
    fail "Forge command not installed: ~/.local/bin/forge belongs to another tool."
  fi
  command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 ||
    fail "Forge command not installed: no sha256sum or shasum to check the download."
  local error
  if ! error="$({ mkdir -p "$CLI_DIR" && mkdir "$CLI_DOWNLOAD_DIR"; } 2>&1)"; then
    fail "Forge command not installed: ${error:-could not write to $CLI_DIR}."
  fi
  download_cli || fail "Forge command not installed: could not download it from $CLI_DOWNLOAD_URL."
  check_cli || fail "Forge command not installed: the download did not match its checksum."
  if ! error="$({ chmod 755 "$CLI_DOWNLOAD_DIR/forge" && mv -f "$CLI_DOWNLOAD_DIR/forge" "$CLI_PATH"; } 2>&1)"; then
    fail "Forge command not installed: ${error:-could not write $CLI_PATH}."
  fi
  done_step "Installed the forge command to ~/.local/bin/forge."
}

# The line the install adds to the developer's startup file.
PATH_LINE='export PATH="$HOME/.local/bin:$PATH"'

# The startup file of the developer's login shell, relative to ~, or nothing
# for a shell the install doesn't set up. macOS terminals start bash as a
# login shell, which reads only the first of its three login files, so a new
# ~/.bash_profile would hide an existing ~/.profile.
startup_file() {
  case "$(basename "${SHELL:-}")" in
    zsh) echo ".zshrc" ;;
    bash)
      if [ "$(uname)" = Darwin ]; then
        local file
        for file in .bash_profile .bash_login .profile; do
          if [ -e "$HOME/$file" ]; then
            echo "$file"
            return
          fi
        done
        echo ".bash_profile"
      else
        echo ".bashrc"
      fi
      ;;
  esac
}

# The install can't change the PATH of the terminal that ran it, so when
# ~/.local/bin isn't on it, the line goes in the startup file for new
# terminals.
add_to_path() {
  case ":$PATH:" in
    *":$CLI_DIR:"*) return ;;
  esac
  local file
  file="$(startup_file)"
  if [ -n "$file" ] && grep -qxF "$PATH_LINE" "$HOME/$file" 2>/dev/null; then
    note_step "Open a new terminal to use forge."
  elif [ -n "$file" ] && printf '\n%s\n' "$PATH_LINE" 2>/dev/null >>"$HOME/$file"; then
    note_step "Added ~/.local/bin to your PATH in ~/$file." "Open a new terminal to use forge."
  else
    note_step "~/.local/bin is not on your PATH." "Add it to your shell's startup file to use forge."
  fi
}

install_cli
add_to_path

# By full path, so another tool's forge earlier on PATH never runs. Stdin is
# this script under `curl | bash`, so the command gets none; its key prompt
# reads the terminal directly.
"$CLI_PATH" install </dev/null
