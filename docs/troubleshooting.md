# Troubleshooting

## Looking at what OpenCode loaded

```sh
opencode debug config   # configuration sources, in load order
opencode debug agents   # each agent's model, prompt and permission rules
opencode debug paths    # data, config, cache and state folders
opencode models         # the models on offer: only the catalog's
opencode --print-logs --standalone   # a private server, logging to the terminal
```

Run them from a project folder: they show that project's configuration.

## Errors

- **`opencode: /etc/opencode/opencode.json is missing; refusing to start`.**
  The running NixOS generation doesn't have the module. Rebuild, or boot
  one that does.
- **`opencode sandbox: start OpenCode in a project folder, not in …`.**
  Every command fails like this when OpenCode was started in your home
  folder, or in a folder whose nearest `.git` is your home folder (a
  dotfiles repository). Start OpenCode in a project.
- **`opencode sandbox: /tmp/opencode-<uid> is not yours; remove it`.**
  Another account created that folder first. Remove it (as root if need
  be) and run the command again.
- **A project's `opencode.json`, `.opencode/` or `AGENTS.md` has no
  effect.** Project configuration is off by default; see
  [third-party-projects.md](third-party-projects.md) for the alternatives
  and for what `projectConfig = true` allows.
- **"No such file or directory" for a path that exists.** The sandbox hides
  it. See [sandbox.md](sandbox.md#changing-it) to add the narrowest path.
- **A command isn't found.** The sandbox keeps `PATH`, but
  `~/.nix-profile` is hidden. Add the tool with
  `programs.opencode.extraTools`, or start OpenCode in the project's dev
  shell.
- **Downloads fail.** Commands have no network unless the project is in
  `~/.config/opencode/sandbox-network`.
- **`nix build`, `nix develop` or `nix-shell` fails.** The daemon socket is
  hidden on purpose. Enter the dev shell before starting OpenCode.
- **`git submodule update` fails.** `.git/modules` is read-only; run it
  yourself.
- **"Blocked by configuration policy".** A policy in
  `/etc/opencode/opencode.json` refused it; see
  [permissions.md](permissions.md#refused-by-policy). Change
  `bashRules` or the module if you really want it.
- **A model is missing, or `/models` shows only some.** The catalog is the
  whole list, on purpose: add the model to `programs.opencode.catalog`
  and rebuild.
- **A model fails with no endpoints available.** Its routing excludes every
  zero-data-retention endpoint that fits. Check `output` (endpoints that
  allow less are skipped), `quantizations` and `ignore` against the
  model's providers on OpenRouter.
- **A reasoning variant fails.** The model doesn't accept that effort.
  Narrow its `efforts` in the catalog. The lists for GLM-5.4 and Qwen4
  are guesses, as OpenCode 2.3's own catalog predates both.

## After a rebuild nothing changed

OpenCode's background service keeps the environment it started with. The
wrapper stops it once after each rebuild, but a service started by a
different `opencode` (a second installation, an older generation still
running) survives. Stop it yourself:

```sh
opencode service stop
```

## Leftovers from the OpenCode 1 module

The earlier module linked its agents and commands into
`~/.config/opencode` at every start. Those links still load, with the old
prompts and rules, until removed:

```sh
ls -l ~/.config/opencode                   # look for agents -> /nix/store/…
rm ~/.config/opencode/agents ~/.config/opencode/commands
```

`rm` without `-r` removes only links; it refuses real folders. Also check
`~/.config/opencode/opencode.jsonc`: an old copy may still hold `update`,
`share` and `policies`, which now come from the managed file. Compare it
with `config/opencode.jsonc`.

The old module wrote plans to `~/.opencode/plan/`; they now go to each
project's `.plans/`. Move any you still need.
