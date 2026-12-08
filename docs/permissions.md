# Permissions

What the model may do without asking, what asks, and what is refused. Two
mechanisms are involved, and the difference matters.

## Policies and permissions

**Policies** are in `/etc/opencode/opencode.json` and are checked before
any rule anyone else wrote. They only allow or deny. Nothing else can lift
a denial: not your config, a project's files, an agent's own rules,
`--auto` or approving a prompt.

**Permissions** are ordered rules, `{action, resource, effect}` with effect
`allow`, `ask` or `deny`; the last matching rule wins. Every configuration
file's rules are added to every agent in load order, and each agent's own
rules come last. So an agent file (a project's, with `projectConfig` on)
can turn any ask into an allow. Permissions are conveniences, not a
boundary.

`*` in a resource matches anything, `/` included. A resource for a path
inside the project is relative (`src/main.rs`, `.git/config`); outside it,
absolute (`/home/you/.bashrc`).

## Refused by policy

| What                            | Policy                                                                                                                                                                                                                                                                                                                              |
| ------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| providers                       | everything but `openrouter`                                                                                                                                                                                                                                                                                                         |
| plugins, MCP servers            | all (they would run outside the sandbox)                                                                                                                                                                                                                                                                                            |
| web search providers            | all (outside OpenRouter's zero data retention)                                                                                                                                                                                                                                                                                      |
| commands                        | `sudo`, `su`, `doas`, `pkexec`, `run0`; `dd`, `mkfs*`, `wipefs`, `shred`, `cryptsetup`, `zfs`, `zpool`; `nixos-rebuild`, `nix-channel`, `nix-env`, `nix-collect-garbage`, `nix profile`, `nix store`; `reboot`, `poweroff`, `shutdown`, `halt`; `git push`, `git clean`, `git filter-branch`, `git filter-repo`, `git reset --hard` |
| reading or editing (file tools) | `~/.ssh`, `~/.gnupg`, `~/.aws`, `~/.kube`, `~/.docker`, `~/.password-store`, `~/.mozilla`, `~/.config/{gh,sops,chromium}`, `~/.local/share/keyrings`, `~/.codex`, `~/.claude`, `~/.netrc`, `~/.git-credentials`, OpenCode's database (`~/.local/share/opencode/opencode*.db*`, your key and every session)                          |
| `.env` files                    | reading and editing `*.env` and `*.env.*`; `*.env.example` is allowed                                                                                                                                                                                                                                                               |
| editing (file tools)            | `.git/hooks/`, `.git/config`, `.git/modules/`, `.envrc`, `.opencode/`, `opencode.json(c)`, `~/.config/opencode`, OpenCode's data and state folders                                                                                                                                                                                  |

The command list is the Codex module's, and every `deny` in `bashRules`
becomes a policy. Command rules match the start of each command, so `env
git push` slips past them; the sandbox still stops it (no network, no
credentials).

## Permissions

Every agent starts from these, in `/etc/opencode/opencode.json`:

| Action                 | Rule                                                                 |
| ---------------------- | -------------------------------------------------------------------- |
| `read`, `glob`, `grep` | allow                                                                |
| `edit`                 | ask (covers the edit, write and patch tools, and removing worktrees) |
| `external_directory`   | ask: any file tool reaching outside the project                      |
| `webfetch`             | ask                                                                  |
| `websearch`            | deny                                                                 |
| `question`             | allow                                                                |
| `subagent`             | deny, except `researcher`                                            |
| `shell`                | allow, then `bashRules`                                              |

`bashRules` asks before `git -c`, `git -C` (they can run other programs or
hide the subcommand), `git restore`, `git stash drop` and `clear`, `git
worktree remove`, `git checkout --`, `git branch -D` (they discard work),
`ssh`, `scp`, `rsync`, `systemctl`, `docker` and `podman`.

Then each agent adds its own:

| Agent      | Adds                                                                                                               |
| ---------- | ------------------------------------------------------------------------------------------------------------------ |
| plan       | edit deny, except `.plans/`; shell ask, except `readOnlyBash`; `sed -i`, `perl -i`, `tee` denied; redirection asks |
| build      | edit allow inside the project; ask for absolute paths (outside it)                                                 |
| researcher | edit, shell and subagents denied                                                                                   |

`opencode debug agents` prints each agent's full list. It also shows
OpenCode's built-in rules first (`* allow`, `.env` asks, a plan rule for
`~/.opencode/plan`); later rules override them, and the policies above
apply regardless.

## Changing the rules

- **Commands:** `programs.opencode.bashRules`, pairs of pattern and effect.
  Append to the defaults with
  `options.programs.opencode.bashRules.default ++ [ [ "npm publish *" "deny" ] ]`;
  a plain list replaces them.
- **What plan runs without asking:** `programs.opencode.readOnlyBash`.
- **Per project:** with `projectConfig` on, a project's `opencode.json`
  can add `permissions`, and its `.opencode/agents/<name>.md` rules for one
  agent. These can loosen asks but not policies.
- **One session:** `opencode --auto` approves every ask. Policies and the
  sandbox still apply.
