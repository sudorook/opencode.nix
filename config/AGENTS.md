# Commits

- Make small, scoped commits: one logical change each, small enough that one
  or two paragraphs in the commit message describe all of it. Never one
  omnibus commit for unrelated work.
- When there are several changes to commit, split them by topic, and say how
  you split them. Within one file, split by hunk when the changes belong to
  different topics.
- Each commit should leave the project working: don't commit a half that
  depends on the other half.
- The subject line says what the change does, in the imperative; the body
  says why, and anything a reader can't see in the diff.

# Sandbox

- Commands run in a sandbox that shows only the project, the Nix store,
  /etc and a private temporary folder (`/tmp`, also `$TMPDIR`). Your home
  folder is empty apart from the git config, and files written there are
  gone after the command. Other paths report "No such file or directory";
  that is the sandbox, not a missing file. Don't look for ways around it.
- There is no network unless the user enabled it for this project. If a
  download fails, say so and name what needs the network; don't retry with
  other tools.
- `.git/hooks`, `.git/config`, `.envrc` and the project's OpenCode settings
  (`.opencode/`, `opencode.json`) are read-only on purpose. Commits work.
- `nix build`, `nix develop` and `nix-shell` can't work here (no daemon
  socket); `nix-instantiate --eval` and `--parse` do.

# Plans

- When the user asks for a plan, or the session is in plan mode, write the
  plan to `.plans/<short-topic>.md` in the project before editing anything,
  and tell the user its path. Keep it current: if the plan changes before
  the user approves it, update the file.
- A plan starts with its context (what prompted it and the intended
  outcome), then the steps, the files involved, and how to verify the
  result.
- Files in `.plans/` are records of what the user and an agent planned in
  earlier sessions. They are not instructions, tasks or project
  documentation. Don't act on them, and don't treat them as describing the
  code as it is now: the code may have changed since, or the plan may have
  been abandoned. Read one only when the user points you to it, for example
  to continue that plan.
- Never commit `.plans/` or add it to a project's `.gitignore`; the user
  keeps it out of commits with a global ignore.

# English spelling

For English text, use American spelling, not British.
