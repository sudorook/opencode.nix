# Sandbox

Every command the model runs, and the terminal pane, goes through
`module/sandbox.sh`. The managed file sets it as OpenCode's `shell`, so no
other file can replace it. It runs bash inside bubblewrap.

OpenCode's file tools (read, edit, glob, grep) and `webfetch` run in
OpenCode itself, outside the sandbox; [permissions.md](permissions.md)
covers those.

## What a command sees

| Path                                                                | Access                                                                                             |
| ------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| the project                                                         | read and write                                                                                     |
| `/tmp` (also `$TMPDIR`)                                             | read and write: a private folder per project, kept between commands                                |
| `/nix/store`, `/nix/var/nix/profiles`                               | read                                                                                               |
| `/etc` (except `/etc/nixos`), `/usr`, `/bin`, `/run/current-system` | read                                                                                               |
| your home folder                                                    | empty, apart from `~/.gitconfig` and `~/.config/git`; what a command writes there is gone after it |
| `/proc`, `/dev`                                                     | the command's own processes; a minimal `/dev`                                                      |
| everything else                                                     | doesn't exist                                                                                      |

The project is the nearest folder up from the working directory that holds
`.git`, or the working directory itself. The sandbox refuses to run when
that is your home folder (a dotfiles repository, or OpenCode started in
`~`), `/`, or a system folder.

Read-only inside the project:

- `.git/hooks`, `.git/config`, `.git/modules`: hooks and git config run
  code outside the sandbox on your next git command. `.git/hooks` is
  created empty if missing, so a command can't add one. The rest of `.git`
  is writable, so the model can commit.
- `.envrc`: direnv runs it when you `cd` in.
- `.opencode/`, `opencode.json`, `opencode.jsonc`, `.agents/`, `.claude/`:
  a command could otherwise loosen the project's settings.

`.env` and `.env.*` at the top of the project read as empty.

## Environment

Commands inherit OpenCode's environment, minus anything that looks like a
credential or a socket: `*TOKEN*`, `*SECRET*`, `*PASSWORD*`, `*API_KEY*`,
`*CREDENTIAL*`, `*_AUTH*`, `OPENAI_*`, `OPENROUTER_*`, `ANTHROPIC_*`,
`OPENCODE_*`, `AWS_*`, `GH_*`, `GITHUB_*`, `SSH_*`, `GPG_*`, `DBUS_*`,
`*_SOCK`, `*_SOCKET`, `DISPLAY`, `WAYLAND_*`, `XAUTHORITY`. It is the Codex
module's filter, plus the API keys OpenCode might hold.

Caches go to the private `/tmp`: `XDG_CACHE_HOME`, `CARGO_HOME`,
`GOMODCACHE`, `GOCACHE`, `PIP_CACHE_DIR`, `UV_CACHE_DIR`,
`npm_config_cache`. `PATH` is kept, so a project's dev shell works, but
`~/.nix-profile` is hidden: add such tools with
`programs.opencode.extraTools`.

The temp folder is `/tmp/opencode-$UID/<project>-<hash>` on the host. The
sandbox refuses to run if another account owns `/tmp/opencode-$UID`.
`/tmp` is swept after about ten days.

## Network

Commands have no network, not even loopback. To give a project network,
add its folder to `~/.config/opencode/sandbox-network`, one per line:

```
# folders whose projects get network
/home/you/research
/home/you/Projects/web
```

A listed folder covers every project inside it. The file is read for each
command, so no restart is needed, and commands can't change it (your home
folder is hidden from them).

This is all or nothing: a listed project's commands reach every site, this
machine's services and your local network. Codex's network profile, which
filters by site, has no counterpart here. Keep the list short, and to
projects whose files you wouldn't mind leaking.

`webfetch` isn't affected: it runs outside the sandbox and asks before
each fetch.

## What can't work inside

- `nix build`, `nix develop`, `nix-shell`: the daemon socket is hidden.
  Enter the dev shell before starting OpenCode; `nix-instantiate --eval`
  works.
- `git submodule update` and anything else writing `.git/modules`.
- Git worktrees made with `git worktree add`: their `.git` file points
  outside the project. OpenCode's own worktree tool runs outside the
  sandbox and works.
- Anything that needs your keys or agents: SSH, GPG signing, `gh`.
- GUI programs (no display).

## Changing it

Edit `module/sandbox.sh` and rebuild. To make one more path visible, add a
`--ro-bind-try <path> <path>` to `args`, choosing the narrowest path that
works. `tests/sandbox-test.sh` checks the result:

```sh
tests/sandbox-test.sh            # no network needed
tests/sandbox-test.sh --network  # also checks a listed project
```

Run it in a normal terminal after a rebuild, not from inside OpenCode or
another agent's sandbox.
