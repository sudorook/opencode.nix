# OpenCode on NixOS

A NixOS module (no flakes or home-manager needed) for
[OpenCode](https://opencode.ai) 2, set up to:

- use only OpenRouter, with zero data retention on every request
- offer only the models listed in the module, open-weight ones by default
- run the model's commands in a sandbox that shows only the project and the
  Nix store, with no network unless you allow it per project
- refuse destructive commands, plugins and MCP servers
- turn off sharing, update checks and web search

It is the OpenCode counterpart of the Codex and Claude Code modules next to
it, with the same command rules, the same `.plans/` workflow and the same
theme.

## Files

| Path                | Goes to               | Purpose                                                                                              |
| ------------------- | --------------------- | ---------------------------------------------------------------------------------------------------- |
| `default.nix`       |                       | the module: options, models, agents, permissions, the wrapped `opencode`                             |
| `module/sandbox.sh` | the Nix store         | the shell OpenCode runs commands in (bubblewrap)                                                     |
| `prompts/`          | `/etc/opencode/`      | the plan and researcher prompts, their shared harness text, `/implement`                             |
| `config/`           | `~/.config/opencode/` | personal preferences: `opencode.jsonc`, `cli.json`, `AGENTS.md`, the Nightfox theme, `/commit-dates` |
| `install.sh`        |                       | copies `config/` into place                                                                          |
| `tests/`            |                       | `sandbox-test.sh`: checks the sandbox without calling a model                                        |
| `docs/`             |                       | the documentation, listed at the end                                                                 |

The module writes `/etc/opencode/opencode.json`, OpenCode's managed
configuration. It loads after every other file and its policies are
checked first, so neither your config nor a project's can loosen them.
`config/` holds personal taste; edit it freely.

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

Coming from the OpenCode 1 version of this module, remove its leftover
links first; see [troubleshooting.md](docs/troubleshooting.md#leftovers-from-the-opencode-1-module).

## First run

1. In OpenRouter's privacy settings, allow only zero-data-retention
   endpoints. The module asks for them on every request; the account
   setting also covers models a project defines itself.
2. Create an API key there and run `opencode auth login openrouter`.
3. Run `opencode` in a project folder, not in `~`. The plan agent starts.

## Working with it

1. **Plan.** Describe the change. The plan agent (Kimi K3.1 Pro) reads the
   code, asks what's unclear, and writes `.plans/<name>.md`. It can't edit
   anything else, and asks before any command that isn't read-only.
2. **Implement.** It ends with `/implement .plans/<name>.md`. Run that: the
   build agent (Qwen4 35B A3B) follows the plan step by step, edits inside
   the project without asking, runs the plan's checks, and stops to report
   when something doesn't match.
3. **Commit.** Commits work in the sandbox; `git push` is refused, so
   publishing stays yours.

`/models` changes the model of the current agent in this session; pick a
reasoning effort there too (`#low`, `#high`). To change an agent's model
for good, set `programs.opencode.roles`.

The models are Kimi K3.1 Pro, GLM-5.4, GLM-5.3 Flash, Qwen4 35B A3B and
DeepSeek V4.1 Flash, plus, still with zero data retention, Claude Opus,
Sonnet and Haiku 5.5 and GPT-5.6 Sol and Terra. The list is fixed by the
module, not by the OpenCode release; see
[configuration.md](docs/configuration.md#models) to change it.

## Network

The model's commands have no network. For a project that needs it, add its
folder to `~/.config/opencode/sandbox-network`, one per line. It takes
effect at the next command, and it is all or nothing: every site, and your
local network too. See [sandbox.md](docs/sandbox.md#network).

## Project configuration

OpenCode has no trust prompt: a project's `opencode.json`, `.opencode/` and
`AGENTS.md` would load as soon as you start OpenCode in it, including a
repository you just cloned. So the module turns project configuration off,
as Codex ignores a project it hasn't trusted. Your own
`~/.config/opencode/AGENTS.md` still loads. Read
[third-party-projects.md](docs/third-party-projects.md) before setting
`programs.opencode.projectConfig = true`.

## What a change needs

| You change                                      | Then                                          |
| ----------------------------------------------- | --------------------------------------------- |
| an option, `default.nix`, `module/`, `prompts/` | `sudo nixos-rebuild switch`, restart OpenCode |
| `config/`                                       | `./install.sh`, restart OpenCode              |
| `~/.config/opencode/sandbox-network`            | nothing                                       |

## Documentation

| Page                                                 | Contents                                                                    |
| ---------------------------------------------------- | --------------------------------------------------------------------------- |
| [Third-party projects](docs/third-party-projects.md) | project configuration: why it's off, what turning it on allows              |
| [Security and privacy](docs/security.md)             | what OpenCode does by default, what the module changes, what it can't cover |
| [Configuration](docs/configuration.md)               | options, installed files, configuration layers, models, agents, prompts     |
| [Permissions](docs/permissions.md)                   | what is refused, asked or allowed, per agent, and how to change it          |
| [Sandbox](docs/sandbox.md)                           | what commands can reach, network per project, extending it                  |
| [Troubleshooting](docs/troubleshooting.md)           | debug commands, known errors, upgrading from the OpenCode 1 module          |
