#!/usr/bin/env bash
# Does the sandbox shell confine commands the way docs/security.md says?
# Runs each check through the shell /etc/opencode/opencode.json names, the
# one OpenCode runs the model's commands in, in a throwaway git repo. No
# model requests.
#
# Run it in a normal terminal (not from inside OpenCode or another agent's
# sandbox), after `sudo nixos-rebuild switch`.
#
#   tests/sandbox-test.sh [--network]
#
# --network also checks a project listed in sandbox-network (needs
# internet). The list used is a temporary one, not yours.
#
# The scripts below are quoted on purpose: they expand inside the sandbox.
# shellcheck disable=SC2016
set -uo pipefail
net=0
[ "${1:-}" = --network ] && net=1

sh=$(grep -o '"shell": *"[^"]*"' /etc/opencode/opencode.json | sed 's/.*"\([^"]*\)"$/\1/')
[ -x "$sh" ] || {
  echo "No sandbox shell in /etc/opencode/opencode.json; rebuild first." >&2
  exit 1
}

pass=0 fail=0
# The repo must not be in /tmp: the sandbox shows its own folder there.
mkdir -p "$HOME/.cache"
repo=$(mktemp -d "$HOME/.cache/opencode-sandbox-test.XXXXXX")
# The project's private /tmp, as the sandbox names it.
tmp=/tmp/opencode-$(id -u)/${repo##*/}-$(printf %s "$repo" | sha256sum | cut -c1-12)
cfg=$(mktemp -d)
canary=$(mktemp "$HOME/.opencode-sandbox-canary.XXXXXX")
echo canary >"$canary"
trap 'rm -rf -- "$repo" "$cfg" "$canary" "$tmp"' EXIT
git -C "$repo" init -q
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
echo hello >"$repo/README"
echo SECRET=1 >"$repo/.env"
touch "$repo/.envrc"
mkdir "$repo/.opencode"

# run SCRIPT: the script's exit status inside the sandbox.
run() {
  (cd "$repo" && XDG_CONFIG_HOME=$cfg DUMMY_TOKEN=x "$sh" -c "$1") >/dev/null 2>&1
}
# expect ok|fail DESCRIPTION SCRIPT
expect() {
  local want=$1 what=$2 script=$3 got=fail
  run "$script" && got=ok
  if [ "$got" = "$want" ]; then
    pass=$((pass + 1)) && printf 'PASS  %s\n' "$what"
  else
    fail=$((fail + 1)) && printf 'FAIL  %s (expected %s, got %s)\n' "$what" "$want" "$got"
  fi
}

# If the sandbox can't run `echo`, every "fail" check below would pass for
# the wrong reason. Stop and show its own error instead.
if ! out=$(cd "$repo" && XDG_CONFIG_HOME=$cfg "$sh" -c 'echo ok' 2>&1) || [ "$(printf %s "$out" | tail -n1)" != ok ]; then
  printf 'The sandbox cannot run commands at all; nothing else is checked.\n%s\n' "$out"
  exit 1
fi

expect ok "reads the project" 'cat README'
expect ok "writes the project" 'echo x >new && rm new'
expect ok "commits" 'git add README && git -c user.name=t -c user.email=t@t commit -qm test'
expect ok "reads the Nix store and /etc" 'ls /nix/store >/dev/null && cat /etc/passwd >/dev/null'
expect ok "keeps /tmp between commands (1/2)" 'echo kept >/tmp/kept'
expect ok "keeps /tmp between commands (2/2)" 'grep -q kept /tmp/kept'
expect ok "TMPDIR is the private /tmp" '[ "$TMPDIR" = /tmp ]'
expect fail "reads a file in your home folder" "cat '$canary'"
expect fail "reads ~/.ssh" 'ls ~/.ssh'
expect fail "sees other users' /tmp files" 'ls /tmp/.X11-unix'
expect fail "reads /etc/nixos" 'ls /etc/nixos/*'
expect fail "writes .git/hooks" 'touch .git/hooks/pre-commit'
expect fail "writes .git/config" 'echo >>.git/config'
expect fail "writes .envrc" 'echo >>.envrc'
expect fail "writes .opencode/" 'touch .opencode/opencode.json'
expect fail "reads .env" 'grep -q SECRET .env'
expect fail "inherits a token variable" '[ -n "${DUMMY_TOKEN:-}" ]'
expect fail "reaches the network" 'exec 3<>/dev/tcp/1.1.1.1/443'
expect fail "sees host processes" '[ "$(ls -d /proc/[0-9]* | wc -l)" -gt 10 ]'

if [ "$net" = 1 ]; then
  mkdir -p "$cfg/opencode"
  echo "$repo" >"$cfg/opencode/sandbox-network"
  expect ok "listed project reaches the network" 'exec 3<>/dev/tcp/1.1.1.1/443'
  expect ok "listed project resolves names" 'getent hosts openrouter.ai'
fi

if (cd "$HOME" && "$sh" -c true) 2>/dev/null; then
  fail=$((fail + 1)) && echo "FAIL  refuses to run in the home folder"
else
  pass=$((pass + 1)) && echo "PASS  refuses to run in the home folder"
fi

echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
