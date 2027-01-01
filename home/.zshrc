# =========================================================
# Powerlevel10k Instant Prompt (MUST stay at the top)
# =========================================================
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi


# =========================================================
# Aliases
# =========================================================
alias c="clear"

# Power / Network (macOS)
alias deepsleep='networksetup -setairportpower en0 off && pmset sleepnow'
alias wakesetup='networksetup -setairportpower en0 on && blueutil --power 1'

# Git
alias graph='git log --oneline --graph --decorate --all'

# Shutdown
alias nos='sudo shutdown -h +30'
alias sa3a='sudo shutdown -h +60'


# =========================================================
# Oh My Zsh
# =========================================================
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"

plugins=(
  git
  docker
  terraform
  terragrunt
  brew
  colored-man-pages
  kubectl
  pip

  zsh-completions
  zsh-autocomplete
  zsh-autosuggestions
  zsh-syntax-highlighting
  zsh-history-substring-search
  autoswitch_virtualenv
)

# Guarded so a fresh machine still opens a usable shell if OMZ is missing.
[[ -r "$ZSH/oh-my-zsh.sh" ]] && source "$ZSH/oh-my-zsh.sh"


# =========================================================
# PATH & Environment
# =========================================================
export PATH="$HOME/.local/bin:$PATH"

# Pyenv
export PYENV_ROOT="$HOME/.pyenv"
[[ -d "$PYENV_ROOT/bin" ]] && export PATH="$PYENV_ROOT/bin:$PATH"
if command -v pyenv >/dev/null 2>&1; then
  eval "$(pyenv init -)"
fi

# Autojump (Homebrew, distro package, or user-local fallback)
for _autojump_script in \
  /usr/local/etc/profile.d/autojump.sh \
  /opt/homebrew/etc/profile.d/autojump.sh \
  /usr/share/autojump/autojump.sh \
  /etc/profile.d/autojump.sh \
  "$HOME/.autojump/etc/profile.d/autojump.sh"; do
  if [[ -r "$_autojump_script" ]]; then
    source "$_autojump_script"
    break
  fi
done
unset _autojump_script

# Windsurf (Codeium)
[[ -d "$HOME/.codeium/windsurf/bin" ]] && export PATH="$HOME/.codeium/windsurf/bin:$PATH"

# Antigravity
[[ -d "$HOME/.antigravity/antigravity/bin" ]] && export PATH="$HOME/.antigravity/antigravity/bin:$PATH"


# =========================================================
# Key Bindings
# =========================================================
bindkey "^[b" backward-word      # Alt + Left
bindkey "^[f" forward-word       # Alt + Right
bindkey "^[[1;5D" backward-word  # Ctrl + Left
bindkey "^[[1;5C" forward-word   # Ctrl + Right


# =========================================================
# Powerlevel10k Config
# =========================================================
# Loaded for instant prompt and as the fallback prompt engine.
# Oh My Posh below is the active prompt, matching the original setup.
[[ -f "$HOME/.p10k.zsh" ]] && source "$HOME/.p10k.zsh"


# =========================================================
# Oh My Posh
# =========================================================

# Available themes (for reference / rotation)
THEMES_URLS=(
  "1_shell"
  "M365Princess"
  "clean-detailed"
  "atomic"
  "slim"
  "quick-term"
  "poshmon"
  "markbull"
  "lambdageneration"
  "kushal"
  "hul10"
  "free-ukraine"
  "emodipt-extend"
  "easy-term"
  "craver"
  "cloud-context"
  "blueish"
  "blue-owl"
)

# Active theme
if command -v oh-my-posh >/dev/null 2>&1; then
  eval "$(oh-my-posh init zsh --config "$HOME/.config/oh-my-posh/themes/clean-detailed.omp.json")"
fi

# bun completions
[[ -s "$HOME/.oh-my-zsh/completions/_bun" ]] && source "$HOME/.oh-my-zsh/completions/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
[[ -d "$BUN_INSTALL/bin" ]] && export PATH="$BUN_INSTALL/bin:$PATH"

# OpenClaw Completion
[[ -f "$HOME/.openclaw/completions/openclaw.zsh" ]] && source "$HOME/.openclaw/completions/openclaw.zsh"

# opencode
[[ -d "$HOME/.opencode/bin" ]] && export PATH="$HOME/.opencode/bin:$PATH"
