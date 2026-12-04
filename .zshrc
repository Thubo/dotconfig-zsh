# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
# if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
#   source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
# fi

# -----------------------------------------------------------------------------
# PATH & Locale
# -----------------------------------------------------------------------------
typeset -U path PATH

# Initialize Homebrew environment early (sets HOMEBREW_PREFIX, MANPATH, INFOPATH)
if [[ -z "${HOMEBREW_PREFIX:-}" ]]; then
  for _brew_bin in \
    /opt/homebrew/bin/brew \
    /usr/local/bin/brew \
    /home/linuxbrew/.linuxbrew/bin/brew \
    "$HOME/.linuxbrew/bin/brew" \
    "${commands[brew]:-}"; do
    if [[ -n "$_brew_bin" && -x "$_brew_bin" ]]; then
      eval "$("$_brew_bin" shellenv)"
      break
    fi
  done
  unset _brew_bin
fi

# Enforce PATH precedence (highest priority first) — also recovers from macOS
# path_helper pushing /usr/bin ahead of Homebrew in login shells / tmux.
_prepend_paths=(
  "$HOME/.local/bin"
  "$HOME/.bin"
)
if [[ -n "${HOMEBREW_PREFIX:-}" ]]; then
  _prepend_paths+=("$HOMEBREW_PREFIX/bin" "$HOMEBREW_PREFIX/sbin")
fi
_prepend_paths+=("/usr/local/bin" "/usr/local/sbin")

_existing_prepend=()
for _dir in "${_prepend_paths[@]}"; do
  [[ -d "$_dir" ]] && _existing_prepend+=("$_dir")
done
path=("${_existing_prepend[@]}" $path)
[[ -d "$HOME/.lmstudio/bin" ]] && path+=("$HOME/.lmstudio/bin")
unset _prepend_paths _existing_prepend _dir

export LANG="en_US.UTF-8"
export LC_CTYPE="en_US.UTF-8"

# -----------------------------------------------------------------------------
# Oh My Zsh & Plugins
# -----------------------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"
ZSH_CUSTOM="$HOME/.zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
HIST_STAMPS="yyyy-mm-dd"

zstyle ':omz:update' mode reminder
zstyle ':omz:update' frequency 6

plugins=()

# Load brew plugin (aliases & completions) when Homebrew is installed
if [[ -n "${HOMEBREW_PREFIX:-}" ]] || (( $+commands[brew] )); then
  plugins+=(brew)
fi
[[ "$OSTYPE" == darwin* && -n "${ITERM_SESSION_ID:-}" ]] && plugins+=(iterm2)

# Core cross-platform plugins
plugins+=(
  alias-finder
  colorize
  extract
  git
  rsync
  ssh-agent
  zsh-z
)

# Tool-specific plugins (loaded only when installed)
_has_cmd() {
  (( $+commands[$1] ))
}

_has_dir() {
  local dir
  for dir in "$@"; do
    [[ -d "$dir" ]] && return 0
  done
  return 1
}

_has_cmd op      && plugins+=(1password)
_has_cmd docker  && plugins+=(docker docker-compose)
_has_cmd fzf     && plugins+=(zsh-fzf-history-search fzf-tab)
_has_cmd helm    && plugins+=(helm)
_has_cmd kubectl && plugins+=(kubectl)

if _has_cmd asdf || _has_dir "$HOME/.asdf"; then
  plugins+=(asdf)
fi

if _has_cmd gcloud || [[ -n "${CLOUDSDK_HOME:-}" ]] || _has_dir \
  "$HOME/google-cloud-sdk" \
  /opt/homebrew/share/google-cloud-sdk \
  /usr/local/share/google-cloud-sdk \
  /usr/share/google-cloud-sdk; then
  plugins+=(gcloud)
fi

unfunction _has_cmd _has_dir

if [[ -r "$ZSH/oh-my-zsh.sh" ]]; then
  source "$ZSH/oh-my-zsh.sh"
fi

# -----------------------------------------------------------------------------
# Completion & Keybindings
# -----------------------------------------------------------------------------
# Enable classic zsh completion listing on ambiguous matches
setopt AUTO_LIST
setopt LIST_AMBIGUOUS

# Keep Tab completion stable: use fzf-tab only when fzf is installed
if (( $+commands[fzf] )); then
  (( $+widgets[fzf-tab-complete] )) && bindkey -M emacs '^I' fzf-tab-complete
  (( $+widgets[fzf-tab-complete] )) && bindkey -M viins '^I' fzf-tab-complete
else
  (( $+functions[disable-fzf-tab] )) && disable-fzf-tab
  bindkey -M emacs '^I' expand-or-complete
  bindkey -M viins '^I' expand-or-complete
fi

# History navigation & command-line editing
bindkey '^P' up-line-or-search
bindkey '^N' down-line-or-search
bindkey '^x^e' edit-command-line

# -----------------------------------------------------------------------------
# User Configuration & Tools
# -----------------------------------------------------------------------------
export EDITOR="vim"

# fzf key bindings & completion
if (( $+commands[fzf] )) && [[ -f "$HOME/.fzf.zsh" ]]; then
  [[ -z "${FZF_PATH:-}" && -d "$HOME/.fzf" ]] && FZF_PATH="$HOME/.fzf"
  source "$HOME/.fzf.zsh"
fi

# zoxide
if (( $+commands[zoxide] )); then
  eval "$(zoxide init --cmd cd zsh)"
fi

# -----------------------------------------------------------------------------
# MOTD
# -----------------------------------------------------------------------------
# Note: ~/.zsh/p10k.zsh is automatically sourced by Oh My Zsh via ZSH_CUSTOM.
if (( $+commands[dynmotd] || $+functions[dynmotd] )); then
  dynmotd
fi
