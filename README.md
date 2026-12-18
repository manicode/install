<!-- Copyright (c) 2026 Manicode Worldwide, Inc. Proprietary and confidential. -->

# Manicode Installer

One command that sets up Claude Code in a repo to start every chat with the Manicode prompts for the repo's stack.

## Install

Run from the root of the repo:

```bash
curl -fsSL https://raw.githubusercontent.com/manicode/install/main/install.sh | bash
```

It asks for your Manicode API key once per machine. To skip the prompt, export `MANICODE_REGISTRY_API_KEY` first.

It writes:

- `~/.local/bin/forge`: the `forge` command, downloaded from the latest [manicode/forge-cli](https://github.com/manicode/forge-cli/releases) release. If another tool's `forge` is already there, the install stops without changing it.
- `~/.config/forge/api-key`: your API key, readable only by you. Every repo on this machine uses it.
- your shell's startup file (`~/.zshrc`, `~/.bashrc` or `~/.bash_profile`): the line that puts `~/.local/bin` on your PATH, only when it isn't already.
- `.claude/settings.json`: a `SessionStart` hook that runs `forge install prompts --hook` at the start of each chat, to keep the prompts current.
- `.claude/rules/forge/`: the prompts for the repo's stack, so your first chat has them. Not checked in.

Check in `.claude/settings.json`. Re-running it is safe.

To set up another repo, run `forge install` in it.

Each teammate can run the command to save their API key and get the prompts.

## Updates

To update the `forge` command to the latest release, run `forge update`.

## Uninstall

1. In each repo, run `forge uninstall`.
2. On each machine, delete `~/.local/bin/forge` and `~/.config/forge/api-key`.
