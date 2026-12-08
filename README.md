# OpenCode on NixOS

A NixOS module (no flakes or home-manager needed) for
[OpenCode](https://opencode.ai) 2, set up to:

- use only OpenRouter, with zero data retention on every request
- offer only the models listed in the module, open-weight ones by default
- run the model's commands in a sandbox that shows only the project and the
  Nix store, with no network unless you allow it per project
- refuse destructive commands, plugins and MCP servers
- turn off sharing, update checks and web search

[docs/security.md](docs/security.md) explains what OpenCode does by default
and what this changes.

## Files

| Path                  | Goes to                 | Purpose                                                          |
| --------------------- | ----------------------- | ---------------------------------------------------------------- |
| `default.nix`         |                         | the module: models, agents, permissions, a wrapped `opencode`    |
| `module/sandbox.sh`   | the Nix store           | the shell OpenCode runs commands in (bubblewrap)                 |
| `prompts/`            | `/etc/opencode/`        | the plan and researcher prompts, their shared harness text, `/implement` |
| `config/`             | `~/.config/opencode/`   | personal preferences: `opencode.jsonc`, `cli.json`, `AGENTS.md`, the Nightfox theme |
| `install.sh`          |                         | copies `config/` into place                                      |
| `tests/`              |                         | `sandbox-test.sh`: checks the sandbox without calling a model    |

The module writes `/etc/opencode/opencode.json`, OpenCode's managed
configuration. It loads after every other file, and its policies win over
any other file's, so a project can't loosen them. `config/` holds personal
taste; edit it freely.

## Install

```nix
# configuration.nix
{
  imports = [ /path/to/this/repo ];
  programs.opencode.enable = true;
}
```

`sudo nixos-rebuild switch`, then in your own terminal:

```sh
./install.sh            # copies config/; never overwrites opencode.jsonc or cli.json
tests/sandbox-test.sh   # checks the sandbox without calling a model
```

Options (see `default.nix` for all):

- `programs.opencode.catalog`: the models (below).
- `programs.opencode.roles`: which model each agent uses.
- `programs.opencode.extraTools`: tools to add to OpenCode's `PATH`.
- `programs.opencode.bashRules`: commands that ask or are refused.
- `programs.opencode.logRetentionDays`: how long logs are kept (30 days).

## First run

1. In OpenRouter's privacy settings, allow only zero-data-retention
   endpoints. The module asks for them on every request, but the account
   setting also covers anything a project adds.
2. Create an API key there and run `opencode auth login openrouter`.
3. Run `opencode` in a project folder. The plan agent starts.

## Models and agents

OpenCode bundles a model list from its release date, which nixpkgs keeps
fixed. The module replaces it: OpenCode offers exactly the models in
`programs.opencode.catalog` and fetches no list from the internet. To add a
model, give it an entry; its page on OpenRouter lists the id,
release date and context window.

| Agent      | Model (role)            | Does                                                           |
| ---------- | ----------------------- | -------------------------------------------------------------- |
| plan       | Kimi K3.1 Pro (`plan`)  | reads and plans; writes only `.plans/<name>.md`                |
| build      | Qwen4 35B A3B (`build`) | carries out a plan: edits without asking, builds, runs tests   |
| researcher | DeepSeek V4.1 Flash     | read-only survey the plan agent delegates to                   |

The plan agent ends with `/implement .plans/<name>.md`, which hands the plan
to the build agent. Each agent uses its own model until you pick one with
`/models`; that pins the model for the whole session, both agents included.
Reasoning effort is a variant: pick `#low`, `#high` and so on in `/models`.

Also in the list: GLM-5.4, GLM-5.3 Flash, and, still with zero data
retention, Claude Opus, Sonnet and Haiku 5.5 and GPT-5.6 Sol and Terra.

Windows are set below each model's maximum to keep costs down. For a larger
one in a single session:

```sh
OPENCODE_CONFIG_CONTENT="$(opencode-profile large)" opencode   # or max
```

## Network

The model's commands have no network. To give one project network, list
its folder in `~/.config/opencode/sandbox-network`, one per line; a folder
covers the projects inside it:

```
/home/you/research
```

The next command in that project sees the network; no restart needed. Unlike
Codex's network profile, this is all or nothing: every site, and your local
network too. Keep the list to projects you wouldn't mind leaking.

OpenCode's own `webfetch` tool runs outside the sandbox and asks before each
fetch.

## Per-project settings

A project's `opencode.json`, `.opencode/opencode.json` and `.opencode/`
agents and commands load above `~/.config/opencode`. OpenCode has no trust
prompt: they load as soon as you start OpenCode there, including in a
repository you just cloned.

What a project file can't change: the managed file. It can't add providers,
plugins or MCP servers, turn on web search or formatters, change the shell
(so not the sandbox), lift the refused commands, or read your credentials
with the file tools. It can turn asks into allows: reading files outside the
project, `webfetch`, edits. Look at a cloned project's `.opencode/` and
`opencode.json` before starting OpenCode in it.

Commands in the sandbox can't change these files, and the file tools refuse
to.

## What a change needs

| You change                               | Then                                          |
| ---------------------------------------- | --------------------------------------------- |
| `default.nix`, `module/` or `prompts/`   | `sudo nixos-rebuild switch`, restart OpenCode |
| `config/`                                | `./install.sh`, restart OpenCode              |
| `~/.config/opencode/sandbox-network`     | nothing                                       |
| a project's `opencode.json`/`.opencode/` | restart OpenCode in that project              |

A rebuild also stops OpenCode's background service, so the next start uses
the new environment.

## If something fails

- **`opencode sandbox: start OpenCode in a project folder`.** Commands
  never run with your whole home folder writable. Start OpenCode in a
  project, not in `~`.
- **A tool needs a path the sandbox hides.** Add a `--ro-bind-try` for the
  narrowest path in `module/sandbox.sh`, then rebuild.
- **A tool isn't found.** The sandbox keeps your `PATH`, but `~/.nix-profile`
  is hidden. Add it with `programs.opencode.extraTools`, or start OpenCode
  from the project's dev shell.
- **`git submodule update` fails.** `.git/modules` is read-only; run it
  yourself.
- **`nix build` or `nix develop` fails inside OpenCode.** That's by design:
  the daemon socket is hidden. Enter the dev shell before starting OpenCode.
- **A model is missing or old.** Edit `programs.opencode.catalog`; the
  release's own list is ignored on purpose.
