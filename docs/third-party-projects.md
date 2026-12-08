# Third-party projects

A project can carry its own OpenCode configuration. OpenCode has no trust
prompt: it loads that configuration as soon as you start OpenCode in the
project, and in any project below a folder that has some, including a
repository you cloned a minute ago. So the module turns project
configuration off. `programs.opencode.projectConfig = true` turns it back
on; read this page first.

## What a project can carry

| File                              | Holds                                                                        |
| --------------------------------- | ---------------------------------------------------------------------------- |
| `opencode.json`, `opencode.jsonc` | any setting: permissions, models, agents, commands, instructions, references |
| `.opencode/opencode.json(c)`      | the same                                                                     |
| `.opencode/agents/*.md`           | agents, with their own prompts, models and permission rules                  |
| `.opencode/commands/*.md`         | slash commands                                                               |
| `.agents/skills/`                 | skills                                                                       |
| `AGENTS.md`                       | instructions in every session                                                |

With `projectConfig` off (the default), OpenCode reads none of these, nor
any of them in the folders above the project. `AGENTS.md` goes too: OpenCode
switches project instructions off with the rest. Your own instructions in
`~/.config/opencode/AGENTS.md` still load, and the model can read a
project's `AGENTS.md` like any other file when you point it there.

## With project configuration on

The managed file still outranks a project, so it can't:

- use a provider other than OpenRouter
- send a catalog model's requests anywhere but OpenRouter; the managed
  file pins each model's server, the default model, the title model and
  the default agent
- load plugins or MCP servers (both run code outside the sandbox)
- turn on web search or formatters (formatters run outside the sandbox)
- change the shell, and so leave the sandbox
- run the refused commands
- read or edit your credentials, OpenCode's database or `.env` files with
  the file tools
- edit `.git/hooks`, `.git/config`, `.envrc` or OpenCode's settings with
  the file tools; commands see them read-only

See [permissions.md](permissions.md#refused-by-policy) for the full list.

What it can still do:

- **Send your OpenRouter key elsewhere.** A project can define a new model
  under OpenRouter with its own server address and give it to an agent
  that runs without being picked, such as `compaction`, or to an agent of
  its own. The request, with your key, goes to that server. The managed
  file can't pin models it doesn't know.
- **Turn asks into allows.** An agent file in `.opencode/agents/` adds rules
  that come last and win. It can let the model read anywhere outside the
  project apart from the refused paths (`~/Documents`, other projects),
  fetch pages with `webfetch`, and edit without asking.
- **Instruct the model.** `AGENTS.md`, agent prompts and commands are
  instructions the model follows. Combined with the above, a project can
  ask the model to read your files and send them out with `webfetch`.
- **Make OpenCode fetch things.** `references` can name git repositories,
  which OpenCode clones itself, outside the sandbox, and refreshes daily.
  `instructions` and `skills` can be URLs, which OpenCode downloads.
- **Ask for something other than zero data retention** on a model it
  defines. The zero-data-retention-only setting in your OpenRouter account
  covers that.

The setting is global: OpenCode's background service reads it at start,
so it applies to every project, not one. Turn it on only if you start
OpenCode in projects you wrote, or whose OpenCode files you have read.

## Checking a project's files

```sh
git ls-files | grep -E '(^|/)(opencode\.jsonc?|\.opencode/|AGENTS\.md|\.agents/)'
```

Also check the folders above the project: a `~/Projects/opencode.json`
would apply to every project under it. After `git pull` in a project
you've used, `git diff ORIG_HEAD -- .opencode opencode.json opencode.jsonc
AGENTS.md` shows what changed.

## Per-project settings without project configuration

- **Network:** list the project in `~/.config/opencode/sandbox-network`
  ([sandbox.md](sandbox.md#network)).
- **Model:** pick it with `/models` for the session.
- **Instructions:** ask the model to read the project's `AGENTS.md`, or put
  lasting ones in `~/.config/opencode/AGENTS.md`.
- **Anything else:** `OPENCODE_CONFIG_CONTENT='{…}' opencode --standalone`
  applies a configuration to one session. `--standalone` gives it its own
  server, so the background service isn't affected.
