#!/usr/bin/env bash
# Copy config/ to ~/.config/opencode. A file that differs is backed up next
# to itself as <file>.bak first. opencode.jsonc and cli.json are copied only
# if missing, because OpenCode writes to them too; otherwise the differences
# are shown. Run it in your own terminal, then restart OpenCode.
set -euo pipefail
src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/config
dest_dir=${XDG_CONFIG_HOME:-$HOME/.config}/opencode
cd "$src"
find . -type f | sort | while read -r f; do
  f=${f#./}
  dest=$dest_dir/$f
  if cmp -s "$f" "$dest"; then continue; fi
  case $f in opencode.jsonc | cli.json)
    if [ -e "$dest" ]; then
      echo "== $dest differs from the repo; merge by hand if you want:"
      diff -u "$dest" "$f" || true
      continue
    fi
    ;;
  esac
  mkdir -p "$(dirname "$dest")"
  [ -e "$dest" ] && cp -- "$dest" "$dest.bak"
  cp -- "$f" "$dest"
  echo "installed $dest"
done
