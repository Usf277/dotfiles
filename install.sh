#!/usr/bin/env bash
# =========================================================
# Usf277/dotfiles installer
# Works on macOS and Linux (bash 3.2+).
# =========================================================
set -Eeuo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

# Pinned revisions captured from the original machine, so a fresh VM gets
# the same Oh My Zsh / plugin behaviour.
OMZ_REPO="https://github.com/ohmyzsh/ohmyzsh.git"
OMZ_REV="fb8eb6ccb610ea99351a3c8bb76d147f2571fd02"
POWERLEVEL10K_REPO="https://github.com/romkatv/powerlevel10k.git"
POWERLEVEL10K_REV="36f3045d69d1ba402db09d09eb12b42eebe0fa3b"
OH_MY_POSH_INSTALLER="https://ohmyposh.dev/install.sh"
# Set OH_MY_POSH_VERSION="" to install the latest release instead.
OH_MY_POSH_VERSION="${OH_MY_POSH_VERSION-v33.7.0}"
PYENV_REPO="https://github.com/pyenv/pyenv.git"
BUN_INSTALLER="https://bun.sh/install"
AUTOJUMP_REPO="https://github.com/wting/autojump.git"

MODE="link"          # link | copy
INSTALL_DEPS=1
CHANGE_SHELL=1
FAILURES=0
BACKUP_DIR=""
LINKED_COUNT=0
SKIPPED_COUNT=0

OS=""
PKG=""
SUDO=""
APT_UPDATED=0

if [ -t 1 ]; then
  C_RESET=$'\033[0m'
  C_BLUE=$'\033[1;34m'
  C_GREEN=$'\033[1;32m'
  C_YELLOW=$'\033[1;33m'
  C_RED=$'\033[1;31m'
else
  C_RESET=""
  C_BLUE=""
  C_GREEN=""
  C_YELLOW=""
  C_RED=""
fi

info() { printf '%s==>%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok()   { printf '%s  ok%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%swarning:%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die()  { printf '%serror:%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Installs the shell stack and links this repo's configuration files into $HOME.
Existing files are backed up to ~/.dotfiles-backup-<timestamp>/ first.

Options:
  --copy         Copy config files instead of symlinking them
  --no-deps      Only install/link config files (skip packages, plugins, runtimes)
  --skip-shell   Do not change the login shell to zsh
  -h, --help     Show this help

Environment:
  OH_MY_POSH_VERSION   Oh My Posh release to install (default: v33.7.0,
                       set to an empty string to install the latest release)
EOF
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --copy)       MODE="copy" ;;
      --no-deps)    INSTALL_DEPS=0 ;;
      --skip-shell) CHANGE_SHELL=0 ;;
      -h|--help)    usage; exit 0 ;;
      *)
        printf 'Unknown option: %s\n\n' "$1" >&2
        usage >&2
        exit 2
        ;;
    esac
    shift
  done
}

detect_platform() {
  case "$(uname -s)" in
    Darwin)
      OS="macos"
      ;;
    Linux)
      OS="linux"
      local candidate=""
      for candidate in apt-get dnf yum pacman zypper apk; do
        if command -v "$candidate" >/dev/null 2>&1; then
          PKG="$candidate"
          break
        fi
      done
      ;;
    *)
      die "Unsupported operating system: $(uname -s). Supported: macOS, Linux."
      ;;
  esac

  if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
  fi
}

have_priv() {
  [ "$(id -u)" -eq 0 ] || [ -n "$SUDO" ]
}

run_priv() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif [ -n "$SUDO" ]; then
    "$SUDO" "$@"
  else
    return 1
  fi
}

apt_update() {
  if [ "$APT_UPDATED" -eq 0 ]; then
    info "Refreshing apt package index"
    run_priv env DEBIAN_FRONTEND=noninteractive apt-get update -qq || return 1
    APT_UPDATED=1
  fi
}

pkg_install() {
  local log="" rc=0
  log="$(mktemp "${TMPDIR:-/tmp}/dotfiles-pkg.XXXXXX" 2>/dev/null || true)"
  if [ -z "$log" ]; then
    log="${TMPDIR:-/tmp}/dotfiles-pkg-$$.log"
  fi

  case "$PKG" in
    apt-get)
      if apt_update; then
        run_priv env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$@" >"$log" 2>&1 || rc=$?
      else
        rc=1
      fi
      ;;
    dnf)
      run_priv dnf install -y -q "$@" >"$log" 2>&1 || rc=$?
      ;;
    yum)
      run_priv yum install -y -q "$@" >"$log" 2>&1 || rc=$?
      ;;
    pacman)
      run_priv pacman -Sy --noconfirm --needed "$@" >"$log" 2>&1 || rc=$?
      ;;
    zypper)
      run_priv zypper --non-interactive --quiet install "$@" >"$log" 2>&1 || rc=$?
      ;;
    apk)
      run_priv apk add --no-cache --quiet "$@" >"$log" 2>&1 || rc=$?
      ;;
    *)
      rc=1
      ;;
  esac

  if [ "$rc" -ne 0 ]; then
    warn "Package manager command failed for: $*"
    tail -n 30 "$log" >&2 || true
  fi
  rm -f "$log"
  return "$rc"
}

install_system_dependencies() {
  if [ "$OS" = "macos" ]; then
    local missing="" c=""
    for c in zsh git curl unzip; do
      if ! command -v "$c" >/dev/null 2>&1; then
        missing="$missing $c"
      fi
    done
    if [ -n "$missing" ]; then
      if command -v brew >/dev/null 2>&1; then
        info "Installing missing Homebrew packages:$missing"
        # Intentionally word-split the package list.
        # shellcheck disable=SC2086
        brew install $missing || warn "Homebrew could not install:$missing"
      else
        warn "Missing required commands:$missing. Install Homebrew or Xcode command line tools."
      fi
    else
      ok "Base commands available (zsh, git, curl, unzip)"
    fi
  else
    local need_install=0 bin=""
    for bin in zsh git curl unzip python3; do
      if ! command -v "$bin" >/dev/null 2>&1; then
        need_install=1
      fi
    done
    if [ "$need_install" -eq 0 ]; then
      ok "Base commands already available (zsh, git, curl, unzip, python3)"
      return 0
    fi

    local packages=()
    case "$PKG" in
      apt-get)       packages=(zsh git curl unzip ca-certificates python3) ;;
      dnf|yum)       packages=(zsh git curl unzip ca-certificates coreutils python3) ;;
      pacman)        packages=(zsh git curl unzip ca-certificates coreutils python) ;;
      zypper)        packages=(zsh git curl unzip ca-certificates coreutils python3) ;;
      apk)           packages=(zsh git curl unzip ca-certificates coreutils bash python3) ;;
      *)             warn "No supported package manager found (apt-get, dnf, yum, pacman, zypper, apk)." ;;
    esac

    if [ "${#packages[@]}" -gt 0 ]; then
      if have_priv; then
        info "Installing base packages: ${packages[*]}"
        if pkg_install "${packages[@]}"; then
          ok "Base packages installed"
        else
          warn "Package installation failed; checking for existing commands"
        fi
      else
        warn "No root/sudo access; skipping package installation"
      fi
    fi
  fi

  local missing="" c=""
  for c in zsh git curl unzip; do
    if ! command -v "$c" >/dev/null 2>&1; then
      missing="$missing $c"
    fi
  done
  if [ -n "$missing" ]; then
    die "Missing required commands:$missing. Install them and re-run ./install.sh."
  fi
}

# zsh-autoswitch-virtualenv looks for `python`, while several distros only
# ship `python3`. Provide a user-local shim in ~/.local/bin (already on PATH)
# so the plugin loads cleanly on a fresh server.
ensure_python_command() {
  if command -v python >/dev/null 2>&1; then
    ok "python command available"
    return 0
  fi

  local python3_bin=""
  python3_bin="$(command -v python3 2>/dev/null || true)"
  if [ -z "$python3_bin" ]; then
    warn "Neither python nor python3 is available; autoswitch_virtualenv may be disabled"
    return 1
  fi

  mkdir -p "$HOME/.local/bin"
  if [ -e "$HOME/.local/bin/python" ] || [ -L "$HOME/.local/bin/python" ]; then
    ok "Using existing $HOME/.local/bin/python"
  else
    ln -s "$python3_bin" "$HOME/.local/bin/python"
    ok "Linked $HOME/.local/bin/python -> $python3_bin"
  fi
  return 0
}

# install_git_repo <label> <dir> <url> <rev|""> <marker-file>
install_git_repo() {
  local label="$1" dir="$2" url="$3" rev="${4:-}" marker="$5"

  if [ -e "$dir/$marker" ]; then
    ok "$label already installed"
    return 0
  fi

  if [ -e "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null || true)" ]; then
    warn "$dir exists but does not look like a complete $label install; leaving it untouched"
    return 1
  fi
  if [ -d "$dir" ]; then
    rmdir "$dir" 2>/dev/null || true
  fi
  mkdir -p "$(dirname "$dir")"

  if [ -n "$rev" ]; then
    if (
      git init -q "$dir" &&
      git -C "$dir" remote add origin "$url" &&
      git -C "$dir" fetch -q --depth 1 origin "$rev" >/dev/null 2>&1 &&
      git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
    ); then
      if [ -e "$dir/$marker" ]; then
        ok "Installed $label @ ${rev:0:8}"
        return 0
      fi
      warn "$label @ ${rev:0:8} did not contain $marker; retrying with the default branch"
    else
      warn "Could not fetch the pinned revision for $label; trying the default branch"
    fi
    rm -rf "$dir"
  fi

  if git clone -q --depth 1 "$url" "$dir" && [ -e "$dir/$marker" ]; then
    ok "Installed $label"
    return 0
  fi

  rm -rf "$dir"
  warn "Failed to install $label from $url"
  return 1
}

install_oh_my_zsh() {
  info "Setting up Oh My Zsh"
  install_git_repo "Oh My Zsh" "$HOME/.oh-my-zsh" "$OMZ_REPO" "$OMZ_REV" "oh-my-zsh.sh"
}

install_plugins() {
  info "Setting up Oh My Zsh custom plugins and Powerlevel10k"
  local rc=0 name="" url="" rev="" marker=""
  while IFS='|' read -r name url rev marker; do
    [ -n "$name" ] || continue
    install_git_repo "$name" "$HOME/.oh-my-zsh/custom/plugins/$name" "$url" "$rev" "$marker" || rc=1
  done <<'PLUGINS'
zsh-completions|https://github.com/zsh-users/zsh-completions.git|978e79e12c44b5b1d3e1e2920c537002087b82c2|zsh-completions.plugin.zsh
zsh-autocomplete|https://github.com/marlonrichert/zsh-autocomplete.git|cfc3fd9a75d0577aa9d65e35849f2d8c2719b873|zsh-autocomplete.plugin.zsh
zsh-autosuggestions|https://github.com/zsh-users/zsh-autosuggestions.git|c3d4e576c9c86eac62884bd47c01f6faed043fc5|zsh-autosuggestions.plugin.zsh
zsh-syntax-highlighting|https://github.com/zsh-users/zsh-syntax-highlighting.git|e0165eaa730dd0fa321a6a6de74f092fe87630b0|zsh-syntax-highlighting.plugin.zsh
zsh-history-substring-search|https://github.com/zsh-users/zsh-history-substring-search.git|87ce96b1862928d84b1afe7c173316614b30e301|zsh-history-substring-search.plugin.zsh
autoswitch_virtualenv|https://github.com/MichaelAquilina/zsh-autoswitch-virtualenv.git|e3e93d3c1dd85f00d8d88f3d127e223037893bfa|autoswitch_virtualenv.plugin.zsh
terragrunt|https://github.com/jkavan/terragrunt-oh-my-zsh-plugin.git|29a643bfaf63b4da4ef2995ae1bfccf759472862|terragrunt.plugin.zsh
PLUGINS

  install_git_repo "Powerlevel10k theme" \
    "$HOME/.oh-my-zsh/custom/themes/powerlevel10k" \
    "$POWERLEVEL10K_REPO" "$POWERLEVEL10K_REV" "powerlevel10k.zsh-theme" || rc=1

  return "$rc"
}

install_oh_my_posh() {
  if command -v oh-my-posh >/dev/null 2>&1 || [ -x "$HOME/.local/bin/oh-my-posh" ]; then
    ok "Oh My Posh already installed"
    return 0
  fi

  if [ -n "$OH_MY_POSH_VERSION" ]; then
    info "Installing Oh My Posh $OH_MY_POSH_VERSION"
  else
    info "Installing the latest Oh My Posh"
  fi

  mkdir -p "$HOME/.local/bin"
  local tmp log
  tmp="$(mktemp -d)"
  log="$tmp/install.log"

  if ! curl -fsSL "$OH_MY_POSH_INSTALLER" -o "$tmp/install.sh"; then
    warn "Could not download the Oh My Posh installer"
    rm -rf "$tmp"
    return 1
  fi

  if [ -n "$OH_MY_POSH_VERSION" ]; then
    if ! bash "$tmp/install.sh" -d "$HOME/.local/bin" -v "$OH_MY_POSH_VERSION" >"$log" 2>&1; then
      warn "Oh My Posh $OH_MY_POSH_VERSION failed to install; retrying with the latest release"
      bash "$tmp/install.sh" -d "$HOME/.local/bin" >"$log" 2>&1 || true
    fi
  else
    bash "$tmp/install.sh" -d "$HOME/.local/bin" >"$log" 2>&1 || true
  fi

  if [ -x "$HOME/.local/bin/oh-my-posh" ]; then
    local version=""
    version="$("$HOME/.local/bin/oh-my-posh" version 2>/dev/null || true)"
    ok "Installed Oh My Posh${version:+ $version}"
    rm -rf "$tmp"
    return 0
  fi

  warn "Oh My Posh installation failed:"
  sed -n '1,20p' "$log" >&2 || true
  rm -rf "$tmp"
  return 1
}

install_pyenv() {
  if command -v pyenv >/dev/null 2>&1 || [ -x "$HOME/.pyenv/bin/pyenv" ]; then
    ok "pyenv already installed"
    return 0
  fi
  if [ -e "$HOME/.pyenv" ] && [ -n "$(ls -A "$HOME/.pyenv" 2>/dev/null || true)" ]; then
    warn "$HOME/.pyenv already exists but pyenv is not installed there; leaving it untouched"
    return 1
  fi

  info "Installing pyenv into $HOME/.pyenv"
  if git clone -q --depth 1 "$PYENV_REPO" "$HOME/.pyenv" && [ -x "$HOME/.pyenv/bin/pyenv" ]; then
    ok "Installed pyenv"
    return 0
  fi

  rm -rf "$HOME/.pyenv"
  warn "pyenv installation failed"
  return 1
}

install_bun() {
  if command -v bun >/dev/null 2>&1 || [ -x "$HOME/.bun/bin/bun" ]; then
    ok "Bun already installed"
    return 0
  fi
  if [ -e "$HOME/.bun" ] && [ -n "$(ls -A "$HOME/.bun" 2>/dev/null || true)" ]; then
    warn "$HOME/.bun exists but the bun binary is missing; leaving it untouched"
    return 1
  fi

  info "Installing Bun"
  local tmp_home log
  tmp_home="$(mktemp -d)"
  log="$tmp_home/install.log"

  if ! curl -fsSL "$BUN_INSTALLER" -o "$tmp_home/install.sh"; then
    warn "Could not download the Bun installer"
    rm -rf "$tmp_home"
    return 1
  fi

  # Run in a throwaway HOME so the Bun installer cannot edit shell rc files.
  if HOME="$tmp_home" BUN_INSTALL="$tmp_home/.bun" bash "$tmp_home/install.sh" >"$log" 2>&1 &&
     [ -x "$tmp_home/.bun/bin/bun" ]; then
    rm -rf "$HOME/.bun"
    mv "$tmp_home/.bun" "$HOME/.bun"
    local version=""
    version="$("$HOME/.bun/bin/bun" --version 2>/dev/null || true)"
    ok "Installed Bun${version:+ $version}"
    rm -rf "$tmp_home"
    return 0
  fi

  warn "Bun installation failed:"
  sed -n '1,20p' "$log" >&2 || true
  rm -rf "$tmp_home"
  return 1
}

has_autojump() {
  [ -r /usr/local/etc/profile.d/autojump.sh ] ||
    [ -r /opt/homebrew/etc/profile.d/autojump.sh ] ||
    [ -r /usr/share/autojump/autojump.sh ] ||
    [ -r /etc/profile.d/autojump.sh ] ||
    [ -r "$HOME/.autojump/etc/profile.d/autojump.sh" ]
}

install_autojump() {
  if has_autojump; then
    ok "autojump already installed"
    return 0
  fi

  info "Installing autojump"
  if [ "$OS" = "macos" ]; then
    if command -v brew >/dev/null 2>&1; then
      brew install autojump >/dev/null 2>&1 || true
    fi
  elif have_priv && [ -n "$PKG" ]; then
    pkg_install autojump >/dev/null 2>&1 || true
  fi

  if has_autojump; then
    ok "Installed autojump"
    return 0
  fi

  # Fallback for systems without an autojump package: user-local install.
  local tmp
  tmp="$(mktemp -d)"
  if command -v python3 >/dev/null 2>&1 &&
     git clone -q --depth 1 "$AUTOJUMP_REPO" "$tmp/autojump" >/dev/null 2>&1 &&
     (cd "$tmp/autojump" && python3 install.py --force -d "$HOME/.autojump" >/dev/null 2>&1) &&
     [ -r "$HOME/.autojump/etc/profile.d/autojump.sh" ]; then
    rm -rf "$tmp"
    ok "Installed autojump (user-local)"
    return 0
  fi

  rm -rf "$tmp"
  warn "autojump could not be installed automatically"
  return 1
}

install_completion() {
  if [ -d "$HOME/.oh-my-zsh" ]; then
    mkdir -p "$HOME/.oh-my-zsh/completions"
    cp -f "$DOTFILES_DIR/completions/_bun" "$HOME/.oh-my-zsh/completions/_bun"
  fi
}

backup_target() {
  local target="$1" rel dest base candidate n
  if [ -z "$BACKUP_DIR" ]; then
    base="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
    candidate="$base"
    n=1
    while [ -e "$candidate" ]; do
      candidate="$base-$n"
      n=$((n + 1))
    done
    BACKUP_DIR="$candidate"
  fi

  rel="${target#"$HOME"/}"
  dest="$BACKUP_DIR/$rel"
  mkdir -p "$(dirname "$dest")"
  mv "$target" "$dest"
  printf '    backed up %s -> %s\n' "$target" "$dest"
}

link_file() {
  local src="$1" target="$2" action=""

  if [ ! -e "$src" ]; then
    warn "Missing repository file: $src"
    return 1
  fi

  if [ "$MODE" = "copy" ]; then
    if [ -f "$target" ] && [ ! -L "$target" ] && cmp -s "$src" "$target"; then
      SKIPPED_COUNT=$((SKIPPED_COUNT + 1))
      return 0
    fi
    action="copied"
  else
    if [ -L "$target" ] && [ "$(readlink "$target")" = "$src" ]; then
      SKIPPED_COUNT=$((SKIPPED_COUNT + 1))
      return 0
    fi
    action="linked"
  fi

  if [ -e "$target" ] || [ -L "$target" ]; then
    backup_target "$target"
  fi

  mkdir -p "$(dirname "$target")"
  if [ "$MODE" = "copy" ]; then
    cp "$src" "$target"
  else
    ln -s "$src" "$target"
  fi

  LINKED_COUNT=$((LINKED_COUNT + 1))
  printf '    %s %s\n' "$action" "$target"
}

link_configs() {
  if [ "$MODE" = "copy" ]; then
    info "Installing configuration files (copy mode)"
  else
    info "Installing configuration files (symlink mode)"
  fi

  link_file "$DOTFILES_DIR/home/.zshrc"    "$HOME/.zshrc"    || return 1
  link_file "$DOTFILES_DIR/home/.p10k.zsh" "$HOME/.p10k.zsh" || return 1
  link_file "$DOTFILES_DIR/home/.gitconfig" "$HOME/.gitconfig" || return 1

  link_file "$DOTFILES_DIR/home/.config/git/ignore"           "$HOME/.config/git/ignore"           || return 1
  link_file "$DOTFILES_DIR/home/.config/neofetch/config.conf" "$HOME/.config/neofetch/config.conf" || return 1
  link_file "$DOTFILES_DIR/home/.config/htop/htoprc"          "$HOME/.config/htop/htoprc"          || return 1
  link_file "$DOTFILES_DIR/home/.config/btop/btop.conf"       "$HOME/.config/btop/btop.conf"       || return 1
  link_file "$DOTFILES_DIR/home/.config/lvim/config.lua"      "$HOME/.config/lvim/config.lua"      || return 1

  local src=""
  for src in "$DOTFILES_DIR/home/.config/oh-my-posh/themes/"*.omp.json; do
    link_file "$src" "$HOME/.config/oh-my-posh/themes/$(basename "$src")" || return 1
  done
}

set_default_shell() {
  if [ "$CHANGE_SHELL" -ne 1 ]; then
    info "Leaving the login shell unchanged (--skip-shell)"
    return 0
  fi

  local zsh_bin="" current="" user=""
  zsh_bin="$(command -v zsh 2>/dev/null || true)"
  if [ -z "$zsh_bin" ]; then
    warn "zsh was not found; cannot set it as the login shell"
    return 0
  fi

  user="$(id -un)"
  if [ "$OS" = "macos" ]; then
    current="$(dscl . -read "/Users/$user" UserShell 2>/dev/null | awk '{print $2}' || true)"
  else
    current="$(awk -F: -v u="$user" '$1 == u { print $7; exit }' /etc/passwd 2>/dev/null || true)"
  fi

  case "$current" in
    */zsh) return 0 ;;
  esac

  if ! command -v chsh >/dev/null 2>&1; then
    warn "Login shell unchanged (chsh not found). Run manually: chsh -s $zsh_bin"
    return 0
  fi

  info "Setting login shell to $zsh_bin (currently ${current:-unknown})"
  if [ "$(id -u)" -eq 0 ]; then
    if chsh -s "$zsh_bin" "$user" </dev/null >/dev/null 2>&1; then
      ok "Login shell updated"
    else
      warn "Could not change the login shell automatically. Run: chsh -s $zsh_bin"
    fi
  elif [ -n "$SUDO" ] && sudo -n true 2>/dev/null; then
    if sudo -n chsh -s "$zsh_bin" "$user" </dev/null >/dev/null 2>&1; then
      ok "Login shell updated"
    else
      warn "Could not change the login shell automatically. Run: chsh -s $zsh_bin"
    fi
  else
    warn "Login shell unchanged. Run this once after the install: chsh -s $zsh_bin"
  fi
}

main() {
  parse_args "$@"
  detect_platform

  if [ "$INSTALL_DEPS" -eq 1 ]; then
    install_system_dependencies
    if ! ensure_python_command; then FAILURES=$((FAILURES + 1)); fi

    if ! install_oh_my_zsh; then FAILURES=$((FAILURES + 1)); fi
    if ! install_plugins; then FAILURES=$((FAILURES + 1)); fi
    if ! install_oh_my_posh; then FAILURES=$((FAILURES + 1)); fi
    if ! install_pyenv; then FAILURES=$((FAILURES + 1)); fi
    if ! install_bun; then FAILURES=$((FAILURES + 1)); fi
    if ! install_autojump; then FAILURES=$((FAILURES + 1)); fi
  else
    info "Skipping dependency installation (--no-deps)"
  fi

  install_completion
  if ! link_configs; then
    die "Configuration linking failed"
  fi
  set_default_shell

  printf '\n'
  info "Configuration files: $LINKED_COUNT installed, $SKIPPED_COUNT already up to date"
  if [ -n "$BACKUP_DIR" ]; then
    info "Previous configuration backed up to $BACKUP_DIR"
  fi

  if [ "$FAILURES" -gt 0 ]; then
    warn "$FAILURES dependency step(s) failed. Configuration files were still installed."
    printf 'Fix the issue above and run %s again.\n' "$0" >&2
    exit 1
  fi

  ok "Done. Open a new terminal (or reconnect over SSH) to use your shell."
}

main "$@"
