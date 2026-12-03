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
- `.claude/settings.json`: the `manicode` marketplace, `forge@manicode` enabled, and a hook that installs the plugin in each teammate's first chat.
- `.claude/rules/forge/`: the prompts for the repo's stack, so your first chat has them. Not checked in.

Check in `.claude/settings.json`. Re-running it is safe.

To set up another repo, run `forge install-plugin` in it.

Each teammate can run the command to save their API key and get the prompts.

## Updates

The plugin updates itself (`autoUpdate` in the marketplace entry). To update by hand instead, delete `autoUpdate` before checking in. To pin a version, add a `"ref"` branch or tag to the marketplace source, or point the source at your own mirror.

## Opting out

To turn forge off on one machine, add this to the repo's `.claude/settings.local.json`:

```json
{
  "enabledPlugins": {
    "forge@manicode": false
  }
}
```

## Uninstall

1. Remove from the repo's `.claude/settings.json`: `extraKnownMarketplaces.manicode`, `enabledPlugins["forge@manicode"]`, and the `SessionStart` entry whose command adds `manicode/external-claude-code-plugins`.
2. On each machine: `claude plugin uninstall forge@manicode --scope local`, and delete `~/.local/bin/forge` and `~/.config/forge/api-key`.
