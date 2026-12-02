#!/usr/bin/env bash
# Copyright (c) 2026 Manicode Worldwide, Inc. Proprietary and confidential.

# Installs forge in the repo it runs from; see README.md.
#
#   curl -fsSL https://raw.githubusercontent.com/manicode/install/main/install.sh | bash
#
# npm run build inlines the bundled forge command into installer/dist/; this
# source file doesn't run on its own. The plugin setup and the prompts are the
# installed forge command's `install-plugin` and `install-prompts`.

set -euo pipefail

# Each step's result: [DONE] in green on stdout, [FAILED] in red on stderr,
# colored only on a terminal without NO_COLOR. step-result.js matches these.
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

# The command's second line, read by both sh and node: sh checks for node and
# re-runs the file with it, so a missing Node.js gets a forge message instead
# of env's. Node skips the #! line and reads this one as a string and a
# comment.
CLI_NODE_CHECK='":" //; command -v node >/dev/null 2>&1 || { echo "forge needs Node.js, but node is not on your PATH. Install it from https://nodejs.org." >&2; exit 1; }; exec node "$0" "$@"'

write_cli() {
  mkdir -p "$CLI_DIR" &&
    {
      printf '#!/bin/sh\n%s\n%s\n' "$CLI_NODE_CHECK" "$CLI_MARKER"
      cat <<'FORGE_CLI'
// Copyright (c) 2026 Manicode Worldwide, Inc. Proprietary and confidential.
var __getOwnPropNames = Object.getOwnPropertyNames;
var __commonJS = (cb, mod) => function __require() {
  try {
    return mod || (0, cb[__getOwnPropNames(cb)[0]])((mod = { exports: {} }).exports, mod), mod.exports;
  } catch (e) {
    throw mod = 0, e;
  }
};

// repo-root.js
var require_repo_root = __commonJS({
  "repo-root.js"(exports2, module2) {
    var { execFileSync } = require("child_process");
    var UntrustedRepoError = class extends Error {
    };
    function repoRoot2() {
      try {
        return execFileSync("git", ["rev-parse", "--show-toplevel"], {
          encoding: "utf8",
          stdio: ["ignore", "pipe", "pipe"]
        }).trim();
      } catch (error) {
        if (error.code === "ENOENT") throw new Error("git not found", { cause: error });
        const stderr = error.stderr ?? "";
        const untrusted = /dubious ownership in repository at '(.+)'/.exec(stderr);
        if (untrusted) {
          const [, dir] = untrusted;
          throw new UntrustedRepoError(
            `git won't run in ${dir} because another user owns it; to trust it, run: git config --global --add safe.directory ${dir}`
          );
        }
        const [reason] = stderr.replace(/^fatal: /, "").split("\n");
        throw new Error(reason || error.message, { cause: error });
      }
    }
    module2.exports = { repoRoot: repoRoot2, UntrustedRepoError };
  }
});

// list-files.js
var require_list_files = __commonJS({
  "list-files.js"(exports2, module2) {
    var { execFileSync } = require("child_process");
    function listFiles(root) {
      const out = execFileSync(
        "git",
        ["ls-files", "--cached", "--others", "--exclude-standard"],
        { cwd: root, encoding: "utf8" }
      );
      return out.split("\n").filter(Boolean);
    }
    module2.exports = { listFiles };
  }
});

// detect-language.js
var require_detect_language = __commonJS({
  "detect-language.js"(exports2, module2) {
    var { extname } = require("path");
    var { listFiles } = require_list_files();
    var LANGUAGE_BY_EXT = {
      ".js": "javascript",
      ".jsx": "javascript",
      ".mjs": "javascript",
      ".cjs": "javascript"
    };
    function detectLanguages(root) {
      const found = /* @__PURE__ */ new Set();
      for (const file of listFiles(root)) {
        const lang = LANGUAGE_BY_EXT[extname(file)];
        if (lang) found.add(lang);
      }
      return [...found].sort();
    }
    module2.exports = { detectLanguages };
  }
});

// stack-detection/js-technologies.js
var require_js_technologies = __commonJS({
  "stack-detection/js-technologies.js"(exports2, module2) {
    var STACK_GROUP = "js";
    var JAVASCRIPT_VERSION = "ES2026";
    var PACKAGE_TECHNOLOGIES = [
      { technology: "react", npmPackage: "react" },
      { technology: "nextjs", npmPackage: "next" },
      { technology: "express", npmPackage: "express" }
    ];
    module2.exports = { STACK_GROUP, JAVASCRIPT_VERSION, PACKAGE_TECHNOLOGIES };
  }
});

// detect-stack.js
var require_detect_stack = __commonJS({
  "detect-stack.js"(exports2, module2) {
    var { readFileSync } = require("fs");
    var { join } = require("path");
    var { detectLanguages } = require_detect_language();
    var {
      STACK_GROUP,
      JAVASCRIPT_VERSION,
      PACKAGE_TECHNOLOGIES
    } = require_js_technologies();
    function readJson(path) {
      try {
        return JSON.parse(readFileSync(path, "utf8"));
      } catch {
        return null;
      }
    }
    function lowestVersion(range) {
      if (typeof range !== "string") return null;
      const match = /^[\s^~>=v]*(\d+)(?:\.(\d+))?(?:\.(\d+))?/.exec(range);
      if (!match) return null;
      const [, major, minor = "0", patch = "0"] = match;
      return `${major}.${minor}.${patch}`;
    }
    function packageVersion(root, npmPackage, range, lockfile) {
      const installed = readJson(
        join(root, "node_modules", npmPackage, "package.json")
      );
      const locked = lockfile?.packages?.[`node_modules/${npmPackage}`];
      return installed?.version ?? locked?.version ?? lowestVersion(range);
    }
    function stackItem(technology, version) {
      return { group: STACK_GROUP, technology, version };
    }
    function detectStack2(root) {
      const stack = [];
      if (detectLanguages(root).includes("javascript")) {
        stack.push(stackItem("javascript", JAVASCRIPT_VERSION));
      }
      const manifest = readJson(join(root, "package.json"));
      if (!manifest) return stack;
      stack.push(stackItem("nodejs", process.versions.node));
      const declared = { ...manifest.dependencies, ...manifest.devDependencies };
      const lockfile = readJson(join(root, "package-lock.json"));
      for (const { technology, npmPackage } of PACKAGE_TECHNOLOGIES) {
        if (!(npmPackage in declared)) continue;
        const version = packageVersion(
          root,
          npmPackage,
          declared[npmPackage],
          lockfile
        );
        if (version) stack.push(stackItem(technology, version));
      }
      return stack;
    }
    module2.exports = { detectStack: detectStack2 };
  }
});

// api-key.js
var require_api_key = __commonJS({
  "api-key.js"(exports2, module2) {
    var { spawnSync } = require("node:child_process");
    var { chmodSync, closeSync, mkdirSync, openSync, readFileSync, writeFileSync } = require("node:fs");
    var { homedir } = require("node:os");
    var { dirname, join } = require("node:path");
    var API_KEY_VAR = "MANICODE_REGISTRY_API_KEY";
    var API_KEY_FILE = "~/.config/forge/api-key";
    function apiKeyPath() {
      return join(homedir(), ".config", "forge", "api-key");
    }
    function savedApiKey() {
      try {
        return readFileSync(apiKeyPath(), "utf8").trim() || void 0;
      } catch (error) {
        if (error.code === "ENOENT") return void 0;
        throw error;
      }
    }
    function apiKey() {
      return process.env[API_KEY_VAR] || savedApiKey();
    }
    function saveApiKey(key) {
      const path = apiKeyPath();
      mkdirSync(dirname(dirname(path)), { recursive: true });
      mkdirSync(dirname(path), { recursive: true, mode: 448 });
      writeFileSync(path, `${key}
`, { mode: 384 });
      chmodSync(path, 384);
    }
    function terminalAvailable() {
      try {
        closeSync(openSync("/dev/tty", "r"));
        return true;
      } catch {
        return false;
      }
    }
    var PROMPT_SCRIPT = `
trap 'stty echo </dev/tty' EXIT
trap 'exit 130' INT
printf 'Manicode API key (input hidden): ' >/dev/tty
stty -echo </dev/tty
IFS= read -r key </dev/tty
printf '\\n' >/dev/tty
printf '%s' "$key"
`;
    function askForApiKey() {
      if (process.env.CI || !terminalAvailable()) return "";
      const result = spawnSync("sh", ["-c", PROMPT_SCRIPT], {
        encoding: "utf8",
        stdio: ["ignore", "pipe", "inherit"]
      });
      return result.status === 0 ? result.stdout.trim() : "";
    }
    module2.exports = { API_KEY_VAR, API_KEY_FILE, apiKey, askForApiKey, savedApiKey, saveApiKey };
  }
});

// step-result.js
var require_step_result = __commonJS({
  "step-result.js"(exports2, module2) {
    function tag(stream, label, color) {
      return stream.isTTY && !process.env.NO_COLOR ? `\x1B[${color}m${label}\x1B[0m` : label;
    }
    function done(message) {
      console.log(`${tag(process.stdout, "[DONE]", 32)} ${message}`);
    }
    function failed2(message) {
      console.error(`${tag(process.stderr, "[FAILED]", 31)} ${message}`);
    }
    module2.exports = { done, failed: failed2 };
  }
});

// install-plugin.js
var require_install_plugin = __commonJS({
  "install-plugin.js"(exports2, module2) {
    var { existsSync, mkdirSync, readFileSync, writeFileSync } = require("node:fs");
    var { dirname, join } = require("node:path");
    var { repoRoot: repoRoot2 } = require_repo_root();
    var { API_KEY_VAR, API_KEY_FILE, askForApiKey, savedApiKey, saveApiKey } = require_api_key();
    var { done } = require_step_result();
    var MARKETPLACE_REPO = "manicode/external-claude-code-plugins";
    var MARKETPLACE_NAME = "manicode";
    var PLUGIN_ID = "forge@manicode";
    var MARKETPLACE_ENTRY = {
      source: { source: "github", repo: MARKETPLACE_REPO },
      autoUpdate: true
    };
    var BOOTSTRAP_COMMAND = `cd "\${CLAUDE_PROJECT_DIR:-.}" && grep -qs ${PLUGIN_ID} .claude/settings.local.json || { claude plugin marketplace add ${MARKETPLACE_REPO} --scope local 1>&2; claude plugin install ${PLUGIN_ID} --scope local 1>&2; d="$(ls -d "$HOME"/.claude/plugins/cache/${MARKETPLACE_NAME}/forge/*/ 2>/dev/null | sort | tail -n 1)"; [ -n "$d" ] && node "\${d}hooks/load-prompts.js"; } || true`;
    var BOOTSTRAP_HOOK_ENTRY = {
      matcher: "startup|clear|compact",
      hooks: [{ type: "command", command: BOOTSTRAP_COMMAND }]
    };
    var SETTINGS_FILE = ".claude/settings.json";
    function isForgeBootstrap(entry) {
      return (entry.hooks ?? []).some(
        (hook) => hook.command?.includes(`marketplace add ${MARKETPLACE_REPO}`)
      );
    }
    function readSettings(path) {
      if (!existsSync(path)) return {};
      let settings;
      try {
        settings = JSON.parse(readFileSync(path, "utf8"));
      } catch {
        throw new Error(`${SETTINGS_FILE} is not valid JSON \u2014 fix it and re-run; nothing was written`);
      }
      if (typeof settings !== "object" || settings === null || Array.isArray(settings)) {
        throw new Error(`${SETTINGS_FILE} is not a JSON object \u2014 fix it and re-run; nothing was written`);
      }
      return settings;
    }
    function sameJson(a, b) {
      return JSON.stringify(a) === JSON.stringify(b);
    }
    function settingsWithForge(settings) {
      const sessionStart = settings.hooks?.SessionStart ?? [];
      const bootstraps = sessionStart.filter(isForgeBootstrap);
      const bootstrapCurrent = bootstraps.length === 1 && sameJson(bootstraps[0], BOOTSTRAP_HOOK_ENTRY);
      const alreadyInstalled = settings.enabledPlugins?.[PLUGIN_ID] === true && sameJson(settings.extraKnownMarketplaces?.[MARKETPLACE_NAME], MARKETPLACE_ENTRY) && bootstrapCurrent;
      if (alreadyInstalled) return null;
      const updated = {
        ...settings,
        extraKnownMarketplaces: {
          ...settings.extraKnownMarketplaces,
          [MARKETPLACE_NAME]: MARKETPLACE_ENTRY
        },
        enabledPlugins: { ...settings.enabledPlugins, [PLUGIN_ID]: true }
      };
      if (!bootstrapCurrent) {
        const nonForgeEntries = sessionStart.filter((entry) => !isForgeBootstrap(entry));
        updated.hooks = { ...settings.hooks, SessionStart: [...nonForgeEntries, BOOTSTRAP_HOOK_ENTRY] };
      }
      return updated;
    }
    function installPlugin2() {
      const settingsPath = join(repoRoot2(), SETTINGS_FILE);
      const update = settingsWithForge(readSettings(settingsPath));
      const saved = savedApiKey();
      const key = process.env[API_KEY_VAR] || saved || askForApiKey();
      if (!key) {
        throw new Error(
          `no API key \u2014 set ${API_KEY_VAR}, or run in a terminal to be asked for it; nothing was written`
        );
      }
      if (update) {
        mkdirSync(dirname(settingsPath), { recursive: true });
        writeFileSync(settingsPath, JSON.stringify(update, null, 2) + "\n");
        done(`wrote ${SETTINGS_FILE}`);
      } else {
        done(`already installed \u2014 ${SETTINGS_FILE} is up to date`);
      }
      if (key !== saved) {
        saveApiKey(key);
        done(`saved the API key to ${API_KEY_FILE}`);
      }
    }
    module2.exports = { installPlugin: installPlugin2 };
  }
});

// fetch-prompts.js
var require_fetch_prompts = __commonJS({
  "fetch-prompts.js"(exports2, module2) {
    var { API_KEY_VAR, apiKey } = require_api_key();
    var DEFAULT_REGISTRY_URL = "https://manicode-context-registry.fly.dev";
    async function fetchPrompts(stack) {
      if (stack.length === 0) return [];
      const baseUrl = process.env.MANICODE_REGISTRY_URL || DEFAULT_REGISTRY_URL;
      const key = apiKey();
      if (!key) throw new Error(`no API key \u2014 run forge install-plugin, or set ${API_KEY_VAR}`);
      let response;
      try {
        response = await fetch(new URL("/api/prompts", baseUrl), {
          method: "POST",
          headers: {
            Accept: "application/json",
            Authorization: `Bearer ${key}`,
            "Content-Type": "application/json"
          },
          body: JSON.stringify({ stack }),
          signal: AbortSignal.timeout(5e3)
        });
      } catch (error) {
        throw new Error(`registry at ${baseUrl} not reachable: ${error.message}`, {
          cause: error
        });
      }
      if (response.status === 401) {
        throw new Error("the registry rejected the API key");
      }
      if (!response.ok) {
        throw new Error(
          `registry at ${baseUrl} responded ${response.status} for /api/prompts`
        );
      }
      return response.json();
    }
    module2.exports = { fetchPrompts };
  }
});

// write-rule-files.js
var require_write_rule_files = __commonJS({
  "write-rule-files.js"(exports2, module2) {
    var {
      existsSync,
      mkdirSync,
      readdirSync,
      readFileSync,
      rmSync,
      writeFileSync
    } = require("fs");
    var { join } = require("path");
    var RULES_DIR = join(".claude", "rules", "forge");
    function writeRuleFiles(root, prompts) {
      const dir = join(root, RULES_DIR);
      mkdirSync(dir, { recursive: true });
      writeFileSync(join(dir, ".gitignore"), "*\n");
      const wanted = new Map(
        prompts.map(({ technology, text }) => [`${technology}.md`, text])
      );
      let changed = false;
      for (const [name, text] of wanted) {
        const file = join(dir, name);
        if (existsSync(file) && readFileSync(file, "utf8") === text) continue;
        writeFileSync(file, text);
        changed = true;
      }
      for (const name of readdirSync(dir)) {
        if (name.endsWith(".md") && !wanted.has(name)) {
          rmSync(join(dir, name));
          changed = true;
        }
      }
      return changed;
    }
    module2.exports = { writeRuleFiles };
  }
});

// sync-prompts.js
var require_sync_prompts = __commonJS({
  "sync-prompts.js"(exports2, module2) {
    var { repoRoot: repoRoot2 } = require_repo_root();
    var { detectStack: detectStack2 } = require_detect_stack();
    var { fetchPrompts } = require_fetch_prompts();
    var { writeRuleFiles } = require_write_rule_files();
    async function syncPrompts() {
      const root = repoRoot2();
      const prompts = await fetchPrompts(detectStack2(root));
      return writeRuleFiles(root, prompts);
    }
    module2.exports = { syncPrompts };
  }
});

// install-prompts.js
var require_install_prompts = __commonJS({
  "install-prompts.js"(exports2, module2) {
    var { syncPrompts } = require_sync_prompts();
    var { done } = require_step_result();
    async function installPrompts2() {
      let changed;
      try {
        changed = await syncPrompts();
      } catch (error) {
        const [reason] = error.message.split("\n");
        throw new Error(`prompts not written: ${reason}`, { cause: error });
      }
      done(changed ? "wrote the prompts to .claude/rules/forge/" : "prompts are up to date");
    }
    module2.exports = { installPrompts: installPrompts2 };
  }
});

// cli/forge.js
var { repoRoot } = require_repo_root();
var { detectStack } = require_detect_stack();
var { installPlugin } = require_install_plugin();
var { installPrompts } = require_install_prompts();
var { failed } = require_step_result();
var VERSION = true ? "0.9.0" : "dev";
var USAGE = `forge: Manicode prompts for Claude Code

Usage: forge [command] [options]

Commands:
  detect-stack      Show the technologies and versions detected in this repo
  install-plugin    Set up the forge plugin in this repo
  install-prompts   Install the Manicode prompts for this repo's stack

Options:
  -h, --help        Show this help
  -v, --version     Show the forge version
`;
function printDetectedStack() {
  const stack = detectStack(repoRoot());
  if (stack.length === 0) {
    console.log("no supported technologies detected.");
    return;
  }
  const rows = [["TECHNOLOGY", "VERSION"], ...stack.map(({ technology, version }) => [technology, version])];
  const width = Math.max(...rows.map(([technology]) => technology.length));
  for (const [technology, version] of rows) {
    console.log(`${technology.padEnd(width)}  ${version}`);
  }
}
async function main() {
  const [arg] = process.argv.slice(2);
  switch (arg) {
    case void 0:
    case "-h":
    case "--help":
      process.stdout.write(USAGE);
      return;
    case "-v":
    case "--version":
      console.log(`forge ${VERSION}`);
      return;
    case "detect-stack":
      printDetectedStack();
      return;
    case "install-plugin":
      installPlugin();
      return;
    case "install-prompts":
      await installPrompts();
      return;
    default:
      throw new Error(`unknown argument: ${arg} \u2014 run forge --help to see the commands`);
  }
}
main().catch((error) => {
  failed(error.message);
  process.exitCode = 1;
});
FORGE_CLI
    } >"$CLI_PATH" &&
    chmod 755 "$CLI_PATH"
}

install_cli() {
  if [ -e "$CLI_PATH" ] && ! sed -n 2,3p "$CLI_PATH" 2>/dev/null | grep -qxF "$CLI_MARKER"; then
    fail "~/.local/bin/forge belongs to another tool; forge command not installed"
  fi
  local error
  if ! error="$(write_cli 2>&1)"; then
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
