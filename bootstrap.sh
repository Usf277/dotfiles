#!/usr/bin/env bash
# =========================================================
# One-command bootstrap for Usf277/dotfiles.
#
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/Usf277/dotfiles/main/bootstrap.sh)"
#
# Clones the repo into ~/.dotfiles (or $DOTFILES_DIR) and runs install.sh.
# If git is unavailable, downloads the branch tarball with curl or wget instead.
# =========================================================
set -Eeuo pipefail

REPO_URL="https://github.com/Usf277/dotfiles.git"
BRANCH="main"
REPO_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
TARBALL_URL="https://github.com/Usf277/dotfiles/archive/refs/heads/${BRANCH}.tar.gz"

is_nonempty_dir() {
  [ -d "$1" ] && [ -n "$(ls -A "$1" 2>/dev/null || true)" ]
}

if [ -f "$REPO_DIR/install.sh" ]; then
  exec bash "$REPO_DIR/install.sh" "$@"
fi

if is_nonempty_dir "$REPO_DIR"; then
  printf 'error: %s already exists and is not this dotfiles repo.\n' "$REPO_DIR" >&2
  printf 'Set DOTFILES_DIR to a different path and try again.\n' >&2
  exit 1
fi

if command -v git >/dev/null 2>&1; then
  printf 'Cloning %s into %s...\n' "$REPO_URL" "$REPO_DIR"
  mkdir -p "$(dirname "$REPO_DIR")"
  git clone --quiet --depth 1 --branch "$BRANCH" "$REPO_URL" "$REPO_DIR"
  exec bash "$REPO_DIR/install.sh" "$@"
fi

if command -v curl >/dev/null 2>&1; then
  fetch() { curl -fsSL "$1"; }
elif command -v wget >/dev/null 2>&1; then
  fetch() { wget -qO- "$1"; }
else
  printf 'error: git, curl and wget are all missing. Install git or curl first.\n' >&2
  exit 1
fi

printf 'git not found; downloading %s with %s...\n' "$BRANCH" "$(command -v curl >/dev/null 2>&1 && printf curl || printf wget)"
tmp_dir="$(mktemp -d)"
cleanup() { rm -rf "$tmp_dir"; }
trap cleanup EXIT

fetch "$TARBALL_URL" > "$tmp_dir/repo.tar.gz"
mkdir -p "$REPO_DIR"
tar -xzf "$tmp_dir/repo.tar.gz" -C "$REPO_DIR" --strip-components=1

status=0
bash "$REPO_DIR/install.sh" "$@" || status=$?
exit "$status"
