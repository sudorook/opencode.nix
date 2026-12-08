#!@bash@
# shellcheck shell=bash disable=SC2239
# OpenCode's shell. The managed config (/etc/opencode/opencode.json) sets
# `shell` to this script, so every command the model runs, and the terminal
# pane, starts here: `bash -c <command>` or `bash -l`. It runs real bash in
# bubblewrap with only the project, the Nix store, /etc and a private temp
# folder visible. Nothing else in your home folder exists inside.
#
# Only OpenCode's file tools (read, edit, glob, grep) run outside it. Those
# are limited by permissions and by the policies in the managed config.
set -euo pipefail

die() {
  printf 'opencode sandbox: %s\n' "$*" >&2
  exit 126
}

cwd=$(pwd -P)
home=$(cd -- "${HOME:?}" && pwd -P)

# The project: the nearest folder up from here with a .git, else here.
root=$cwd
dir=$cwd
while [ "$dir" != / ]; do
  if [ -e "$dir/.git" ]; then
    root=$dir
    break
  fi
  dir=${dir%/*}
  dir=${dir:-/}
done
# Never the home folder itself (a dotfiles repo) or anything above it.
case $home/ in "$root"/*) die "start OpenCode in a project folder, not in $root" ;; esac
case $root in / | /nix/* | /etc | /etc/* | /run/* | /proc/* | /dev/*) die "won't run commands in $root" ;; esac

# A private temp and cache folder per project, kept between commands. Shown
# as /tmp inside. The parent is checked so another user can't plant it.
base=/tmp/opencode-$(@coreutils@/bin/id -u)
(umask 077 && @coreutils@/bin/mkdir -p "$base")
[ -O "$base" ] && [ ! -L "$base" ] || die "$base is not yours; remove it"
hash=$(printf %s "$root" | @coreutils@/bin/sha256sum | @coreutils@/bin/cut -c1-12)
tmp=$base/${root##*/}-$hash
@coreutils@/bin/mkdir -p "$tmp"

args=(
  --unshare-all
  --die-with-parent
  --ro-bind /nix/store /nix/store
  --ro-bind-try /nix/var/nix/profiles /nix/var/nix/profiles
  --ro-bind-try /run/current-system /run/current-system
  --ro-bind /etc /etc
  --ro-bind-try /bin /bin
  --ro-bind-try /usr /usr
  --proc /proc
  --dev /dev
  --bind "$tmp" /tmp
  # An empty home that lasts one command, with only your git config in it.
  --tmpfs "$home"
  --ro-bind-try "$home/.gitconfig" "$home/.gitconfig"
  --ro-bind-try "$home/.config/git" "$home/.config/git"
  --bind "$root" "$root"
  --chdir "$cwd"
)
# The NixOS configuration may hold more than a command should see.
[ -d /etc/nixos ] && args+=(--tmpfs /etc/nixos)

# Read-only inside the project: what runs code outside the sandbox later
# (git hooks and config, a submodule's too, direnv's .envrc) and OpenCode's
# own project settings, which would otherwise let a command loosen them.
# .git/hooks is created empty if missing, so a command can't add one.
if [ -d "$root/.git" ]; then
  @coreutils@/bin/mkdir -p "$root/.git/hooks"
  args+=(--ro-bind "$root/.git/hooks" "$root/.git/hooks")
  for p in config modules; do
    [ -e "$root/.git/$p" ] && args+=(--ro-bind "$root/.git/$p" "$root/.git/$p")
  done
fi
for p in .envrc .opencode opencode.json opencode.jsonc .agents .claude; do
  [ -e "$root/$p" ] && args+=(--ro-bind "$root/$p" "$root/$p")
done
# .env files at the top of the project read as empty.
for p in "$root"/.env "$root"/.env.*; do
  [ -f "$p" ] && args+=(--ro-bind /dev/null "$p")
done

# Network only for projects listed in ~/.config/opencode/sandbox-network,
# one folder per line; a listed folder covers the projects inside it.
net=0
list=${XDG_CONFIG_HOME:-$home/.config}/opencode/sandbox-network
if [ -f "$list" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%/}
    case $line in '' | '#'*) continue ;; esac
    case $root/ in "$line"/*) net=1 ;; esac
  done <"$list"
fi
if [ "$net" = 1 ]; then
  # DNS on NixOS goes through nscd or systemd-resolved.
  args+=(--share-net --ro-bind-try /run/nscd /run/nscd
    --ro-bind-try /run/systemd/resolve /run/systemd/resolve)
fi

# A separate session stops a command from typing into your terminal. The
# terminal pane (no -c) needs the terminal, so it keeps it.
[ "${1:-}" = -c ] && args+=(--new-session)

# What commands inherit: everything, minus anything that looks like a
# credential or a socket (the same filter as the Codex module).
for v in $(compgen -e); do
  case $v in
  *TOKEN* | *SECRET* | *PASSWORD* | *API_KEY* | *CREDENTIAL* | *_AUTH* | \
    OPENAI_* | OPENROUTER_* | ANTHROPIC_* | OPENCODE_* | AWS_* | GH_* | GITHUB_* | \
    SSH_* | GPG_* | DBUS_* | *_SOCK | *_SOCKET | DISPLAY | WAYLAND_* | XAUTHORITY)
    unset "$v"
    ;;
  esac
done
export TMPDIR=/tmp XDG_CACHE_HOME=/tmp/cache CARGO_HOME=/tmp/cargo \
  GOMODCACHE=/tmp/go/mod GOCACHE=/tmp/go/build PIP_CACHE_DIR=/tmp/cache/pip \
  UV_CACHE_DIR=/tmp/cache/uv npm_config_cache=/tmp/cache/npm

exec @bwrap@ "${args[@]}" -- @bash@ "$@"
