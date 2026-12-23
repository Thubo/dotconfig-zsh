(( $+commands[fzf] )) || return 0

# Configure FZF Settings
if (( $+commands[rg] )); then
  export FZF_CTRL_T_COMMAND='rg --files --no-ignore --follow --glob "!.git/*" --glob "!node_modules/*" --glob "!vendor/*" 2> /dev/null'
fi
export FZF_PREVIEW_WINDOW='right:65%:nohidden'

# Search filenames in directory (defaults to current dir)
fz() {
  local target="${1:-.}"
  vim -c "Files ${target// /\\ }"
}

# Search content of files with ripgrep
fzr() {
  local query="$*"
  vim -c "Rg ${query}"
}

# cd to selected directory
fzd() {
  local root="${1:-.}"
  local dir

  if (( $+commands[fd] )); then
    dir=$(fd --type d --exclude .git . "$root" 2> /dev/null | fzf +m)
  elif (( $+commands[fdfind] )); then
    dir=$(fdfind --type d --exclude .git . "$root" 2> /dev/null | fzf +m)
  else
    dir=$(find "$root" -mindepth 1 \( -name '.*' -prune \) -o -type d -print 2> /dev/null | fzf +m)
  fi

  [[ -n "$dir" ]] && cd -- "$dir"
}

# Fuzzy-search aliases and push selection onto the command line
fza() {
  local query="$*"
  local selected
  selected=$(alias | fzf --query="$query") || return
  [[ -n "$selected" ]] && print -rz -- "${selected%%=*}"
}
