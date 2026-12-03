#!/usr/bin/env bash
# Copyright (c) 2026 Manicode Worldwide, Inc. Proprietary and confidential.

# Installs forge in the repo it runs from; see README.md.
#
#   curl -fsSL https://raw.githubusercontent.com/manicode/install/main/install.sh | bash
#
# It downloads the forge command from the latest release on
# manicode/forge-cli. The plugin setup and the prompts are the installed
# forge command's `install-plugin` and `install-prompts`.

set -euo pipefail

# Each step's result: [DONE] in green on stdout, [FAILED] in red on stderr,
# colored only on a terminal without NO_COLOR. cli/step-result.js matches these.
done_step() {
  if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    printf '\033[32m[DONE]\033[0m %s\n' "$*"
  else
    printf '[DONE] %s\n' "$*"
  fi
}

failed_step() {
  if [ -t 2 ] && [ -z "${NO_COLOR:-}" ]; then
    printf '\033[31m[FAILED]\033[0m %s\n' "$*" >&2
  else
    printf '[FAILED] %s\n' "$*" >&2
  fi
}

fail() {
  failed_step "$*"
  exit 1
}

[ -e .git ] || fail "run this from the root of the git repo adopting forge"
command -v node >/dev/null 2>&1 || fail "forge needs Node.js. Install it from https://nodejs.org, then run the install again."

# The forge command goes where Claude Code's own installer puts claude. A
# forge without the marker on its second or third line belongs to another
# tool and is left alone; earlier installs put it on the second. The rest of
# the install runs the command, so it stops when the command isn't installed.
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
  if [ -e "$CLI_PATH" ] && ! sed -n 2,3p "$CLI_PATH" 2>/dev/null | grep -qxF "$CLI_MARKER"; then
    fail "~/.local/bin/forge belongs to another tool; forge command not installed"
  fi
  command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 ||
    fail "forge command not installed: no sha256sum or shasum to check the download"
  local error
  if ! error="$({ mkdir -p "$CLI_DIR" && mkdir "$CLI_DOWNLOAD_DIR"; } 2>&1)"; then
    fail "forge command not installed: ${error:-could not write to $CLI_DIR}"
  fi
  download_cli || fail "forge command not installed: could not download it from $CLI_DOWNLOAD_URL"
  check_cli || fail "forge command not installed: the download did not match its checksum"
  if ! error="$({ chmod 755 "$CLI_DOWNLOAD_DIR/forge" && mv -f "$CLI_DOWNLOAD_DIR/forge" "$CLI_PATH"; } 2>&1)"; then
    fail "forge command not installed: ${error:-could not write $CLI_PATH}"
  fi
  done_step "installed the forge command to ~/.local/bin/forge"
  case ":$PATH:" in
    *":$CLI_DIR:"*) ;;
    *) echo "~/.local/bin is not on your PATH; add this line to your shell's startup file, then open a new terminal: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
  esac
}

install_cli

# By full path, so another tool's forge earlier on PATH never runs. Stdin is
# this script under `curl | bash`, so the command gets none; its key prompt
# reads the terminal directly.
"$CLI_PATH" install-plugin </dev/null

# Claude Code reads rule files before SessionStart hooks run, so the hook's
# first write would only reach the second chat. A failure only warns: the
# hook tries again at every chat.
if "$CLI_PATH" install-prompts </dev/null; then
  echo "Manicode prompts active in Claude Code"
fi
