# dotfiles

My portable Zsh shell setup: Oh My Zsh, pinned custom plugins, Powerlevel10k, Oh My Posh themes, aliases, key bindings, PATH hooks and terminal preferences.

Built for macOS **and** fresh Linux servers/VMs. Clone it, run one installer, and get the same shell experience.

## Install on a fresh server or VM

### Option A — git (recommended)

```bash
git clone https://github.com/Usf277/dotfiles.git ~/.dotfiles && ~/.dotfiles/install.sh
```

### Option B — one-liner (git not required)

Needs `curl` or `wget` (if `git` is missing, `bootstrap.sh` downloads the branch tarball instead):

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Usf277/dotfiles/main/bootstrap.sh)"
```

If the machine is a bare image with neither `git` nor `curl` (for example a minimal Ubuntu container):

```bash
sudo apt-get update && sudo apt-get install -y git curl
git clone https://github.com/Usf277/dotfiles.git ~/.dotfiles && ~/.dotfiles/install.sh
```

After the installer finishes, reconnect over SSH or run `exec zsh`.

## What the installer does

1. **Installs base packages** with `apt-get`, `dnf`, `yum`, `pacman`, `zypper`, `apk` or Homebrew when available: `zsh`, `git`, `curl`, `unzip`, certificates, `python3`.
   - If the distro has no `python` command (only `python3`), it links `~/.local/bin/python -> python3` so `zsh-autoswitch-virtualenv` loads without warnings.
2. **Installs the shell stack:**
   - Oh My Zsh, pinned to the same commit as the original machine.
   - Custom plugins, pinned to the original commits: `zsh-completions`, `zsh-autocomplete`, `zsh-autosuggestions`, `zsh-syntax-highlighting`, `zsh-history-substring-search`, `autoswitch_virtualenv`, `terragrunt`, plus the Powerlevel10k theme.
   - Oh My Posh `v33.7.0` (override with `OH_MY_POSH_VERSION=vX.Y.Z`, or set it to an empty string for the latest release).
   - `pyenv` in `~/.pyenv`, Bun in `~/.bun`, and `autojump` (package manager, or a user-local fallback).
3. **Installs configuration files into `$HOME`** as symlinks (or copies with `--copy`). Existing files are moved to `~/.dotfiles-backup-<timestamp>/` first.
4. **Copies the Bun completion** into `~/.oh-my-zsh/completions/_bun`.
5. **Sets zsh as the login shell** when it can do so without prompting; otherwise it prints the `chsh` command to run once.

Already-installed plugins, runtimes and configs are left alone on later runs, so re-running the installer is safe.

## Included files

| Path in repo | Installed to | What it is |
| --- | --- | --- |
| `home/.zshrc` | `~/.zshrc` | Aliases, OMZ plugins, PATH, key bindings, prompt setup |
| `home/.p10k.zsh` | `~/.p10k.zsh` | Powerlevel10k config (instant prompt + fallback prompt) |
| `home/.config/oh-my-posh/themes/*.omp.json` | `~/.config/oh-my-posh/themes/` | 19 prompt themes; active theme is `clean-detailed` |
| `home/.gitconfig` | `~/.gitconfig` | Git identity and HTTP/pager preferences |
| `home/.config/git/ignore` | `~/.config/git/ignore` | Global git ignore rules |
| `home/.config/neofetch/config.conf` | `~/.config/neofetch/config.conf` | Neofetch preferences |
| `home/.config/htop/htoprc` | `~/.config/htop/htoprc` | htop preferences |
| `home/.config/btop/btop.conf` | `~/.config/btop/btop.conf` | btop preferences |
| `home/.config/lvim/config.lua` | `~/.config/lvim/config.lua` | LunarVim starter config |
| `completions/_bun` | `~/.oh-my-zsh/completions/_bun` | Bun zsh completion |
| `install.sh` | — | Full installer |
| `bootstrap.sh` | — | Clone/download + install helper |

The installed shell keeps the original aliases (`c`, `graph`, `deepsleep`, `wakesetup`, `nos`, `sa3a`), key bindings, plugin list, theme list and PATH hooks. Hardcoded `/Users/usf277` paths were replaced with `$HOME`, and optional tools are guarded so the shell starts cleanly when they are not installed.

## Options

```text
./install.sh [options]

--copy         Copy config files instead of symlinking them
--no-deps      Only install/link config files (skip packages, plugins, runtimes)
--skip-shell   Do not change the login shell to zsh
-h, --help     Show help
```

The default is symlink mode: editing `~/.zshrc` edits `~/dotfiles/home/.zshrc` directly. Use `--copy` if you prefer independent copies.

Examples:

```bash
~/.dotfiles/install.sh --copy
~/.dotfiles/install.sh --no-deps
OH_MY_POSH_VERSION= ~/.dotfiles/install.sh   # latest Oh My Posh
```

## Updating and customizing

```bash
cd ~/.dotfiles
git pull
./install.sh          # re-run if dependencies or the installer changed
```

- Change your prompt theme by editing the active Oh My Posh line near the bottom of `~/dotfiles/home/.zshrc` (or `~/.zshrc`). Available themes are in `~/.config/oh-my-posh/themes/`.
- Edit any file under `~/dotfiles/home/` in symlink mode, then commit and push:

```bash
cd ~/.dotfiles
git add -A && git commit -m "Update shell config" && git push
```

On another machine, `git pull` is enough for config-only changes.

## Rollback

The installer never deletes your previous configs. If it replaced anything, they are under:

```text
~/.dotfiles-backup-<timestamp>/
```

Restore by removing the symlink and moving the backup file back, or simply run the installer with `--copy` / edit the symlinked files.

## Requirements and notes

- **OS:** macOS or Linux. Supported package managers: `apt-get`, `dnf`, `yum`, `pacman`, `zypper`, `apk`, Homebrew.
- **Nerd Font:** the prompt uses Nerd Font glyphs. On a remote VM your local terminal supplies the font; for a local VM console install any Nerd Font (for example MesloLGS NF). Terminal emulator profiles are machine-local and are not part of this repo.
- **pyenv:** installed, but Python build headers are intentionally left out to keep the bootstrap lean. To build Python versions on Debian/Ubuntu:
  ```bash
  sudo apt-get install -y build-essential libssl-dev zlib1g-dev libbz2-dev \
    libreadline-dev libsqlite3-dev libffi-dev liblzma-dev xz-utils tk-dev
  ```
- **Not installed on purpose:** Docker, kubectl, Helm, Terraform, fzf, eza, Windsurf, Antigravity, OpenCode, OpenClaw, LunarVim and other applications. Their shell hooks (`PATH`, completions) activate automatically only when those tools exist. Oh My Posh prompt segments also hide themselves when a tool is absent.
- **macOS-only aliases:** `deepsleep` and `wakesetup` are preserved; they only work on macOS.
- **No secrets:** SSH keys, cloud credentials, API tokens, shell history, `.claude`, `.kube`, `.aws`, `.azure` and similar files are intentionally excluded.
- **`M365Princess.omp.json`:** the local copy on the source machine was a saved HTML page; this repo ships the valid theme fetched from the upstream Oh My Posh repository.

## Repository layout

```text
dotfiles/
├── bootstrap.sh
├── install.sh
├── completions/
│   └── _bun
└── home/
    ├── .gitconfig
    ├── .p10k.zsh
    ├── .zshrc
    └── .config/
        ├── btop/btop.conf
        ├── git/ignore
        ├── htop/htoprc
        ├── lvim/config.lua
        ├── neofetch/config.conf
        └── oh-my-posh/themes/*.omp.json
```
