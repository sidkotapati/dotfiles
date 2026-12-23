Vibe-coded fork of Kenny's neovim config.

Brain-child of my vscode config but buttery smooth and highly responsive.

Designed to be used in Rex. I love you Mitchell Hashimoto.

## Setup

Install Git, Neovim 0.11.5+, ripgrep, make and a C compiler. If you already have a Neovim config, move `~/.config/nvim` somewhere safe first.

```sh
git clone https://github.com/sidkotapati/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
nvim
```

Let the plugins install on first launch. Keep `~/dotfiles` in place.

For Rex and VS Code, run `./install.sh rex vscode` from `~/dotfiles`.
