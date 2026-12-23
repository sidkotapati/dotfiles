Vibe-coded fork of Kenny's neovim config.

Brain-child of my vscode config but buttery smooth and highly responsive.

Designed to be used in Rex. I love you Mitchell Hashimoto.

## Install

Cloning over HTTPS requires no GitHub sign-in. Install Neovim
0.11.5 or newer, ripgrep, make and a C compiler separately. First launch needs
network access to install plugins. Run these commands on each machine.

```sh
git clone https://github.com/sidkotapati/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

The default links only Neovim. Existing files are never overwritten. Move
any conflicting config to a safe backup first. Keep the checkout in place
because the links point into it. The installer respects XDG_CONFIG_HOME.

## Optional desktop setup

Run `./install.sh rex vscode` or choose either name individually. Rex forwards
Mac shortcuts including Command-P and Command-F to Neovim. VS Code uses
the standard macOS or Linux User/settings.json path. Check the macOS
Neovim path in the settings if Homebrew lives elsewhere.

Review the extension list before installing it with the VS Code CLI.

```sh
while IFS= read -r id; do code --install-extension "$id"; done < vscode/extensions.txt
```

## Maintenance

Edit the linked configs normally. Run `git status` and review changes in
`~/dotfiles` before committing and pushing. Refresh the extension snapshot
with `code --list-extensions > vscode/extensions.txt`. Keep tokens, local
environment files and machine-specific state out of Git. On other machines
run `git pull --ff-only` and restart the affected app. To uninstall, unlink
only the installed symlinks and restore any previous backups.
