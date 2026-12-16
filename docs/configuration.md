# Configuration

Module options, the files and environment the module installs, how
OpenCode layers its configuration, and how to change the models and
agents. Written for OpenCode 2.3 (nixos-26.11).

## Options

All under `programs.opencode`.

| Option             | Default                           | Purpose                                                                                                               |
| ------------------ | --------------------------------- | --------------------------------------------------------------------------------------------------------------------- |
| `enable`           | `false`                           | install the wrapped `opencode`, `opencode-profile` and `/etc/opencode`                                                |
| `package`          | `pkgs.opencode`                   | the OpenCode to wrap; must be `>=2.3.0 <3`                                                                            |
| `catalog`          | ten models, see [Models](#models) | the only models OpenCode offers, by short name                                                                        |
| `roles`            | see [Agents](#agents)             | which catalog entry each agent uses                                                                                   |
| `outputCap`        | `128000`                          | default maximum output tokens for catalog entries that don't set `output`                                             |
| `tools`            | compilers, formatters, linters    | appended to OpenCode's `PATH`, so also to every command's                                                             |
| `extraTools`       | `[]`                              | more of the same, without replacing `tools`                                                                           |
| `promptsDir`       | `./prompts`                       | the agent and command prose (see [Prompts](#prompts))                                                                 |
| `bashRules`        | the Codex module's list           | shell commands that ask or are refused (see [permissions.md](permissions.md))                                         |
| `readOnlyBash`     | `git status`, `rg`, `ls`, …       | commands the plan agent runs without asking                                                                           |
| `projectConfig`    | `false`                           | read projects' `opencode.json`, `.opencode/` and `AGENTS.md` (see [third-party-projects.md](third-party-projects.md)) |
| `logRetentionDays` | `30`                              | delete logs in `~/.local/share/opencode/log` older than this; `null` keeps them                                       |

`tools` covers C/C++ (`clang-tools`), CMake (`gersemi`), Rust (`rustc`,
`cargo`, `rustfmt`, `clippy`), Python (`ruff`), R (`air-formatter`), Bash
(`shellcheck`, `shfmt`), Lua (`stylua`), web (`prettier`), Dockerfiles
(`hadolint`), Nix (`alejandra`) and TOML (`taplo`). OpenCode 2 has no
language-server support, so there are no language servers: the model runs
these tools itself, in the sandbox. A project's dev shell comes first on
`PATH`, so start OpenCode inside it to use the project's own versions.

Example:

```nix
{ options, pkgs, ... }: {
  programs.opencode = {
    enable = true;
    roles.build = "deepseek";
    catalog.kimi.context = 600000;
    extraTools = [ pkgs.nodejs ];
    bashRules = options.programs.opencode.bashRules.default ++ [
      [ "npm publish *" "deny" ]
    ];
  };
}
```

## What the module installs

| Where                                 | What                                                                                  |
| ------------------------------------- | ------------------------------------------------------------------------------------- |
| `/etc/opencode/opencode.json`         | the managed configuration: policies, permissions, the sandbox shell, privacy settings |
| `/etc/opencode/agents/*.md`           | the plan, build and researcher agents                                                 |
| `/etc/opencode/commands/implement.md` | `/implement`                                                                          |
| `opencode` on `PATH`                  | the wrapper (below)                                                                   |
| `opencode-profile` on `PATH`          | prints a larger-window configuration (see [Context windows](#context-windows))        |
| a user tmpfiles rule                  | ages out logs (`logRetentionDays`)                                                    |

The sandbox shell (`module/sandbox.sh`) lives in the Nix store; the managed
file names it. See [sandbox.md](sandbox.md).

The wrapper, before starting OpenCode:

- refuses to start if `/etc/opencode/opencode.json` is missing, e.g. on a
  generation without the module
- sets `OPENCODE_CONFIG` to the module's defaults file (each model's
  window, routing and default effort)
- sets `OPENCODE_MODELS_PATH` to the module's model list, in place of the
  one bundled with the release, and `OPENCODE_DISABLE_MODELS_FETCH=1`, so
  OpenCode doesn't download one
- sets `OPENCODE_DISABLE_AUTOUPDATE`, `OPENCODE_DISABLE_FREE_MODELS` and
  `OPENCODE_DISABLE_CLAUDE_CODE` (no skills from `~/.claude`), and, unless
  `projectConfig` is on, `OPENCODE_DISABLE_PROJECT_CONFIG`
- appends `tools` and `extraTools` to `PATH`
- stops OpenCode's background service once after each rebuild

The last point matters because `opencode` normally connects to a shared
background service, which keeps the environment of whichever `opencode`
started it. A service from before a rebuild would keep the old model list
and settings. `opencode --standalone` runs a private server for one session
instead.

## How configuration layers

OpenCode reads, from lowest to highest priority:

1. `~/.config/opencode/opencode.json(c)`, your preferences
2. the module's defaults (`OPENCODE_CONFIG`)
3. `opencode.json(c)` and `.opencode/` in the project and its parent
   folders, only with `projectConfig` on
4. `OPENCODE_CONFIG_CONTENT`, if set
5. `/etc/opencode/opencode.json`, the managed file

A later file overrides an earlier one key by key; provider and model
settings merge field by field. Permissions don't override: every file's
rules are added to every agent, in this order, and an agent's own rules
come last. The last matching rule wins.

Policies work the other way round: `/etc/opencode`'s policies are checked
before anyone else's and win. That is why everything that must hold is a
policy, and only conveniences are permissions.

`opencode debug config` lists the sources in load order, and `opencode
debug agents` each agent's model, prompt and rules.

## Models

OpenCode normally offers every model in a catalog bundled with its release
and refreshed from models.opencode.ai. nixpkgs keeps the release, and so
the bundled catalog, fixed. The module replaces it: OpenCode offers exactly
the entries in `catalog`, all through OpenRouter, and fetches nothing.

| Key        | Model                    | Window (max) | Note                                          |
| ---------- | ------------------------ | ------------ | --------------------------------------------- |
| `kimi`     | Kimi K3.1 Pro            | 400K (1M)    | planner, and the default for other agents     |
| `glm`      | GLM-5.4                  | 400K (1M)    |                                               |
| `glmFlash` | GLM-5.3 Flash            | 256K (1M)    |                                               |
| `qwen`     | Qwen4 35B A3B            | 256K (1M)    | build; 64K output                             |
| `deepseek` | DeepSeek V4.1 Flash 1017 | 256K (1M)    | researcher and session titles                 |
| `opus`     | Claude Opus 5.5          | 400K (1M)    | through Vertex and Bedrock                    |
| `sonnet`   | Claude Sonnet 5.5        | 400K (1M)    | through Vertex and Bedrock                    |
| `haiku`    | Claude Haiku 5.5         | 100K (1M)    | price rises 5x from 100K prompt tokens        |
| `gpt`      | GPT-5.6 Sol              | 272K (1M)    | through OpenAI and Azure; price doubles above |
| `gptTerra` | GPT-5.6 Terra            | 272K (1M)    | the same                                      |

All of them have zero-data-retention endpoints on OpenRouter; the module
asks for those on every request.

### Catalog entries

| Field        | Required | Meaning                                                                                                                          |
| ------------ | -------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `id`         | yes      | OpenRouter's model id, e.g. `z-ai/glm-5.4`                                                                                       |
| `name`       | yes      | shown in `/models`                                                                                                               |
| `released`   | yes      | `YYYY-MM-DD`; OpenCode sorts by it                                                                                               |
| `context`    | yes      | the window OpenCode uses and compacts within                                                                                     |
| `maxContext` | yes      | the smallest window among the endpoints in use; used by the `max` profile                                                        |
| `output`     | no       | maximum output tokens (default `outputCap`). Endpoints that allow less are skipped, so keep it at or below most endpoints' limit |
| `input`      | no       | input types as MIME types (`text`, `image/png`, `application/pdf`, …); default text only                                         |
| `efforts`    | no       | reasoning efforts, offered as variants (`#high`); empty for none                                                                 |
| `settings`   | no       | OpenRouter request settings: `reasoning.effort` (the default effort), `provider` routing                                         |

`settings.provider` takes OpenRouter's provider routing: `quantizations`
(the module's `no4bit` list excludes 4-bit recompressions), `ignore`
(endpoint tags to skip, e.g. priority tiers or ones with a small window),
`only`, `order`, `sort`. Zero data retention (`zdr`, `data_collection`) is
set for the whole provider in the managed file; don't set it per model.

To add a model, look it up on OpenRouter: the model page gives the id,
release date and window, and the providers tab the endpoints, their
quantization and limits.

```nix
programs.opencode.catalog.minimax = {
  id = "minimax/minimax-m3.1-flash";
  name = "MiniMax M3.1 Flash";
  released = "2026-10-19";
  context = 256000;
  maxContext = 1000000;
  input = [ "text" "image/png" "image/jpeg" "image/webp" ];
  efforts = [ "low" "medium" "high" "xhigh" "max" ];
  settings.provider.quantizations = [ "fp8" "bf16" "fp16" "unknown" ];
};
```

To drop the defaults and list only your own: `catalog = lib.mkForce { … }`.
A role must name an entry that exists; the build fails otherwise.

No prices are listed: OpenRouter reports what each request cost, and
OpenCode shows that.

### Context windows

Each model's `context` is below its maximum to keep requests cheap; OpenCode
compacts the conversation as it nears the window. For one session with
more room (`--standalone` starts a private server that sees the variable;
the background service was started without it):

```sh
OPENCODE_CONFIG_CONTENT="$(opencode-profile large)" opencode --standalone   # 2x, capped at maxContext
OPENCODE_CONFIG_CONTENT="$(opencode-profile max)" opencode --standalone     # maxContext
```

## Agents

| Agent      | Role (default model)    | Prompt                        | Can                                                                  |
| ---------- | ----------------------- | ----------------------------- | -------------------------------------------------------------------- |
| plan       | `plan` (Kimi K3.1 Pro)  | `common.md` + `plan.md`       | read; write `.plans/`; read-only commands without asking, others ask |
| build      | `build` (Qwen4 35B A3B) | OpenCode's own                | edit inside the project without asking; run commands                 |
| researcher | `researcher` (DeepSeek) | `common.md` + `researcher.md` | read only; started by plan                                           |

`roles.default` (Kimi) is the model for agents without their own, and
`roles.title` (DeepSeek) names sessions. `roles.researcher = null` makes
the researcher use its parent session's model. The managed file sets the
default model, the title model and the default agent, so only the module
changes them.

The workflow: the plan agent (the default agent)
reads, asks, and writes `.plans/<name>.md`, ending with `/implement
.plans/<name>.md`. That command starts the build agent, which follows the
plan step by step and stops to report when something doesn't match.

`/models` picks a model for the current agent in the current session; the
other agent keeps its own. To change an agent's model for good, change its
role.

OpenCode's own subagents (`general`, `explore`) exist but can't be started:
the permissions allow only the researcher.

### Prompts

In OpenCode 2 an agent's markdown body replaces OpenCode's whole system
prompt, including its tool guidance and the prompts it tunes for GPT,
Claude and Kimi. So:

- plan and researcher get `prompts/agents/common.md` (the harness basics)
  followed by their role prompt
- build has no body and keeps OpenCode's prompt, plus the tuned one for
  GPT or Claude if you give it one of those models. Its plan-following
  rules are in `prompts/commands/implement.md`, which `/implement` sends
  with the plan.

The prompt files are prose only; the module writes the frontmatter
(model, mode, permissions) and refuses a file that has its own. Point
`promptsDir` at a copy to change them.

## Your own files

`./install.sh` copies `config/` to `~/.config/opencode`:

| File                       | Holds                                                                                     |
| -------------------------- | ----------------------------------------------------------------------------------------- |
| `opencode.jsonc`           | compaction and the file watcher's ignore list. Copied only if missing                     |
| `cli.json`                 | the theme and notifications. Copied only if missing                                       |
| `AGENTS.md`                | instructions for every session: commits, the sandbox, `.plans/`, spelling                 |
| `themes/nightfox.json`     | Nightfox over Plasma's dark background, as in the Claude Code theme; Dayfox in light mode |
| `commands/commit-dates.md` | `/commit-dates <start> [workday] [max N/day]` or `off`: dates new commits to a schedule   |

OpenCode writes to `opencode.jsonc` and `cli.json` itself (`/shell`, the
theme picker), so `install.sh` shows a diff instead of replacing them once
they exist. Anything else it replaces is first copied to `<file>.bak`.

`/commit-dates` is a command, not a skill, because only you can run a
command, and it takes arguments. The model can't start it on its own.
OpenCode also loads skills from `~/.agents/skills`, where other tools may
install their own.

## What a change needs

| You change                                      | Then                                          |
| ----------------------------------------------- | --------------------------------------------- |
| an option, `default.nix`, `module/`, `prompts/` | `sudo nixos-rebuild switch`, restart OpenCode |
| `config/`                                       | `./install.sh`, restart OpenCode              |
| `~/.config/opencode/sandbox-network`            | nothing: the next command reads it            |
