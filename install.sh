#!/bin/sh
set -eu
root=$(CDPATH='' cd "$(dirname "$0")" && pwd -P)
config=${XDG_CONFIG_HOME:-"$HOME/.config"}
case "$(uname -s)" in
  Darwin) code="$HOME/Library/Application Support/Code/User" ;;
  *) code="$config/Code/User" ;;
esac

link() {
  src="$root/$1"
  dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    echo "Already exists. Back up $dst before installing." >&2
    exit 1
  fi
  mkdir -p "$(dirname "$dst")"
  ln -s "$src" "$dst"
  echo "Linked $dst"
}

[ "$#" -gt 0 ] || set -- nvim
for app do
  case "$app" in
    nvim) link .config/nvim "$config/nvim" ;;
    rex) link .config/rex "$config/rex" ;;
    vscode) link vscode/settings.json "$code/settings.json" ;;
    *) echo "Usage: ./install.sh [nvim] [rex] [vscode]" >&2; exit 2 ;;
  esac
done
