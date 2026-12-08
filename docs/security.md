# Security and privacy

What OpenCode does by default, what this module changes, and what it can't
cover. The details are in [permissions.md](permissions.md) and
[sandbox.md](sandbox.md). Written for OpenCode 2.3 (nixos-26.11); run
`tests/sandbox-test.sh` after each OpenCode update.

## OpenCode by default

- **No sandbox.** Commands run as you, with your whole disk, your
  environment (keys and tokens included) and the network.
- **No project trust.** A project's `opencode.json` and `.opencode/` load
  as soon as you start OpenCode there. They can add MCP servers and
  plugins, which run code as you, formatters, providers, permissions that
  allow everything, and models that send your API key to their own server.
- **Permissions are rules, not a boundary.** An agent's own rules come
  last and win, so a project's agent file can undo yours.
- **Network calls of its own:** the model list from models.opencode.ai
  every few minutes, update checks, OpenCode's free models, web search
  providers, session sharing.
- **Reads `~/.claude`** for skills.

## What the module changes

**Project configuration is off** (`projectConfig = false`): OpenCode reads
no project's `opencode.json`, `.opencode/` or `AGENTS.md`, as Codex ignores
an untrusted project's `.codex/`. Everything below holds with it on too,
except where [third-party-projects.md](third-party-projects.md) says.

**`/etc/opencode/opencode.json`** is OpenCode's managed configuration. It
loads after every other file, its settings override theirs, and its
policies are checked before anyone else's. Root owns it.

- Policies (refused whatever a project, agent or `--auto` says):
  - providers other than OpenRouter
  - plugins, MCP servers, web search providers
  - the refused commands: `sudo` and the like, disk tools, system rebuilds
    and garbage collection, `git push`, `git clean`, `git reset --hard`,
    history rewriting (the same list as the Codex module)
  - reading or editing credentials with the file tools: `~/.ssh`,
    `~/.gnupg`, cloud, container and password-store credentials, git
    credentials, `gh`, browser profiles, keyrings, Codex's and Claude
    Code's folders, and OpenCode's own database (your OpenRouter key and
    every session)
  - `.env` files (`.env.example` is allowed)
  - editing what runs code outside the sandbox later (`.git/hooks`,
    `.git/config`, `.git/modules`, `.envrc`) and OpenCode's settings, the
    project's and yours
- `shell` is the sandbox (below), so no project can change it.
- Every catalog model's server is pinned to OpenRouter, as are the
  default model, the title model and the default agent.
- Zero data retention: every OpenRouter request asks for zero-retention
  endpoints that don't collect data.
- Sharing, update checks, web search and formatters are off.
- Permissions: shell commands run without asking, apart from the
  always-ask list (`git -c`, `git -C`, commands that discard work, `ssh`,
  `scp`, `rsync`, `systemctl`, `docker`, `podman`). Edits ask, except for
  the build agent inside the project. Anything outside the project asks.

**The sandbox** (`module/sandbox.sh`) runs every model command, and the
terminal pane, in bubblewrap:

- the project (writable), found by its `.git`
- a private `/tmp` per project, kept between commands, also `$TMPDIR` and
  the cache folders
- `/nix/store`, `/etc` (except `/etc/nixos`), `/usr`, `/bin` and the system
  profile, all world-readable anyway
- an empty home folder with your git config, thrown away after each command
- read-only: `.git/hooks`, `.git/config`, `.git/modules`, `.envrc`,
  `.opencode/`, `opencode.json`; `.env` files at the top of the project
  read as empty
- no network, unless the project is listed in
  `~/.config/opencode/sandbox-network`
- no other processes, and variables that look like credentials or sockets
  removed
- never with your home folder as the project

**The wrapper** gives OpenCode the module's model list in place of the
bundled one, turns off the model list download, update checks, the free
models and `~/.claude`, and refuses to start without the managed file. A
timer deletes logs after 30 days (`logRetentionDays`).

## What it can't cover

- **OpenCode's file tools** (read, edit, glob, grep) and `webfetch` run in
  OpenCode itself, outside the sandbox. Policies keep them from your
  credentials; everything else outside the project only asks.
- **Project configuration, if you turn it on.** There is no trust prompt,
  and the setting covers every project. A project can then turn asks into
  allows, make OpenCode fetch git repositories and URLs outside the
  sandbox, and give a model of its own, with its own server and so your
  OpenRouter key, to an agent like `compaction`. See
  [third-party-projects.md](third-party-projects.md).
- **Network projects.** A listed project's commands reach every site and
  your local network, and can send project files anywhere.
- **Command rules match prefixes.** `env git push` doesn't start with
  `git push`. The sandbox still stops it: no network, no credentials.
- **Prompt injection.** Files and pages can instruct the model. The sandbox
  limits what it can reach, not what it tries.
- **Archives that include `.git`.** Their git config can run commands when
  you use git outside OpenCode. Use `git clone`, which never copies it.
- **Zero data retention depends on the request.** With project
  configuration on, a project can define a model that asks for something
  else. Turn on the zero-data-retention-only setting in your OpenRouter
  account to cover that.

## What leaves your machine

Prompts, the files the model reads and command output go to OpenRouter and
the provider behind each request, which keep none of it under zero data
retention. `webfetch` fetches the pages it asks for, after asking you.
With project configuration on, OpenCode also clones git repositories a
project lists as `references`, and downloads `instructions` and `skills`
given as URLs. Nothing else: no telemetry, model list or update check.

## What stays on disk

| Where                                 | What                               | Kept                                  |
| ------------------------------------- | ---------------------------------- | ------------------------------------- |
| `~/.local/share/opencode/opencode.db` | your OpenRouter key, every session | until deleted                         |
| `~/.local/share/opencode/log/`        | logs                               | 30 days                               |
| `~/.local/share/opencode/` (other)    | command output, snapshots for undo | OpenCode cleans up output itself      |
| `/tmp/opencode-$UID/`                 | per-project temp files and caches  | until `/tmp` is swept (about 10 days) |

Delete old sessions in OpenCode's session list.
