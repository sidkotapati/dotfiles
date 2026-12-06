#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob        # unmatched globs expand to nothing, not to themselves
cd "$(dirname "$0")"

if [[ $EUID -eq 0 ]]; then
  echo "Run this as your normal user, not root (it uses sudo where needed)." >&2
  exit 1
fi

# ---------- helpers ----------

# Ask a yes/no question. Returns success if the answer is yes.
ask() {
  read -rp "$1 [y/N] " reply
  [[ $reply =~ ^[Yy]$ ]]
}

# Print a list file's entries, minus comments (whole-line or trailing) and blanks.
entries() {
  sed -E 's/[[:space:]]*#.*$//; /^[[:space:]]*$/d' "$1"
}

# For each packages/<dir>/*.txt, ask whether to install it, then run the
# given install command with that file's entries appended.
#   usage: install_lists <dir> <install command...>
install_lists() {
  local dir=$1; shift
  local file name
  local -a pkgs

  for file in "$dir"/*.txt; do
    name=$(basename "$file" .txt)
    ask "Install '$name' ($dir)?" || continue

    mapfile -t pkgs < <(entries "$file")
    (( ${#pkgs[@]} )) || { echo "  '$name' is empty, skipping."; continue; }

    "$@" "${pkgs[@]}"
  done
}

# ---------- install commands ----------

pacman_install() {
  sudo pacman -S --needed "$@"
}

ensure_yay() {
  command -v yay &>/dev/null && return 0
  local tmp
  tmp=$(mktemp -d)
  sudo pacman -S --needed base-devel git
  git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
  (cd "$tmp/yay-bin" && makepkg -si)
  rm -rf "$tmp"
}

yay_install() {
  ensure_yay
  yay -S --needed "$@"
}

# ---------- steps ----------

sync_system() {
  if ask "Sync and upgrade the system first (pacman -Syu)?"; then
    sudo pacman -Syu
  fi
}

install_greetd_config() {
  ask "Generate /etc/greetd/config.toml for $USER?" || return 0

  if [[ ! -d /etc/greetd ]]; then
    echo "greetd isn't installed (no /etc/greetd), skipping." >&2
    return 0
  fi

  # Write to a temp name, then rename over the target. A rename replaces an
  # existing file or symlink instead of writing through it.
  sed "s/@USER@/$USER/" templates/greetd-config.toml \
    | sudo tee /etc/greetd/config.toml.new > /dev/null
  sudo mv -f /etc/greetd/config.toml.new /etc/greetd/config.toml
}

stow_packages() {
  local dir
  for dir in */; do
    dir=${dir%/}
    [[ $dir == packages || $dir == templates ]] && continue

    if ask "Stow '$dir'?"; then
      stow -R -t "$HOME" "$dir" || echo "  stow '$dir' failed (conflict?), continuing" >&2
    fi
  done
}

enable_services() {
  if ask "Enable system services?"; then
    entries packages/services.txt | xargs -r -n1 sudo systemctl enable
  fi
  if ask "Enable user services?"; then
    entries packages/user-services.txt | xargs -r -n1 systemctl --user enable
  fi
}

# ---------- run ----------

sync_system
install_lists packages/pacman pacman_install
install_lists packages/aur    yay_install
install_greetd_config
stow_packages          # configs first, so services start with them in place
enable_services

echo "Done. Reboot to start everything cleanly."
