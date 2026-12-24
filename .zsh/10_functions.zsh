get_file_age_seconds() {
  local filename="$1"
  if [[ -z "$filename" || ! -f "$filename" ]]; then
    print -u2 "get_file_age_seconds: file not found or not a regular file: ${filename:-<empty>}"
    return 1
  fi

  zmodload -F zsh/stat b:zstat
  zmodload zsh/datetime

  local -A st
  zstat -H st -- "$filename" || return 1
  print -r -- $(( EPOCHSECONDS - st[mtime] ))
}

wait_for_ssh() {
  if (( $# == 0 )); then
    print -u2 "Usage: wait_for_ssh [ssh_options...] <target> [command...]"
    return 1
  fi

  local -a ssh_opts=()
  local -a args=("$@")
  local i=1

  # Separate leading ssh options from the target host
  while (( i <= $#args )); do
    case "${args[$i]}" in
      --)
        (( i++ ))
        break
        ;;
      -[BbcDEeFIiJLlmOopQRSWw])
        if (( i + 1 > $#args )); then
          print -u2 "wait_for_ssh: option ${args[$i]} requires an argument"
          return 1
        fi
        ssh_opts+=("${args[$i]}" "${args[$((i + 1))]}")
        (( i += 2 ))
        ;;
      -*)
        ssh_opts+=("${args[$i]}")
        (( i++ ))
        ;;
      *)
        break
        ;;
    esac
  done

  if (( i > $#args )); then
    print -u2 "wait_for_ssh: missing target host"
    return 1
  fi

  local target="${args[$i]}"
  local -a remote_cmd=()
  if (( i < $#args )); then
    remote_cmd=("${args[i+1,-1]}")
  fi

  print -r -- "Waiting for SSH on ${target}..."

  until ssh -o ConnectTimeout=3 -o BatchMode=yes "${ssh_opts[@]}" -- "$target" true 2>/dev/null; do
    print -r -- "Host unreachable (or auth/host-key rejected in BatchMode), retrying in 5s..."
    sleep 5
  done

  print -r -- "Host ready. Connecting..."

  # Force TTY allocation (-t) if a remote command is passed
  if (( $#remote_cmd > 0 )); then
    ssh -t "${ssh_opts[@]}" -- "$target" "${remote_cmd[@]}"
  else
    ssh "${ssh_opts[@]}" -- "$target"
  fi
}

updateme() {
  local platform="Unknown (${OSTYPE})"
  case "$OSTYPE" in
    darwin*) platform="macOS" ;;
    linux*)
      if [[ -n "${WSL_DISTRO_NAME:-}" ]]; then
        platform="WSL (${WSL_DISTRO_NAME})"
      else
        platform="Linux"
      fi
      ;;
  esac

  print -r -- ""
  print -r -- "# Updating configs, repos and tools"
  print -r -- ""

  if (( $+commands[vcsh] )); then
    vcsh pull
  fi

  if (( $+commands[vim] )) && [[ -f "$HOME/.vim/autoload/plug.vim" ]]; then
    vim +PlugUpgrade +PlugUpdate +qall
  fi

  if (( $+commands[mr] )); then
    if [[ -f "$ZSH_CUSTOM/.mrconfig" ]]; then
      mr -j10 -m -c "$ZSH_CUSTOM/.mrconfig" up
    fi

    if [[ -f "$HOME/.src/.mrconfig" ]]; then
      mr -j10 -m -c "$HOME/.src/.mrconfig" up
    fi
  fi

  if [[ -f "$HOME/.bin/vcsh" ]] && (( $+commands[curl] )); then
    local vcsh_tmp
    if vcsh_tmp=$(mktemp "$HOME/.bin/vcsh.XXXXXX"); then
      if curl -fsLS -o "$vcsh_tmp" https://github.com/RichiH/vcsh/releases/latest/download/vcsh-standalone.sh; then
        chmod +x "$vcsh_tmp" && mv -f -- "$vcsh_tmp" "$HOME/.bin/vcsh"
      else
        rm -f -- "$vcsh_tmp"
        print -u2 "updateme: failed to download vcsh standalone script"
      fi
    fi
  fi

  print -r -- ""
  print -r -- "# Running update commands for ${platform}"
  print -r -- ""

  if (( $+commands[brew] )); then
    brew update && brew upgrade
  fi

  if (( $+commands[asdf] )); then
    asdf plugin update --all
  fi

  if (( $+commands[gcloud] )); then
    gcloud components update -q
  fi

  if [[ "$OSTYPE" == linux* ]]; then
    if (( $+commands[apt] )); then
      sudo apt update
      sudo apt dist-upgrade -y
      sudo apt autoremove -y --purge
      sudo apt autoclean
      if (( $+commands[dkms] )); then
        dkms status
      fi
    fi

    if (( $+commands[docker] )) && docker ps &> /dev/null; then
      print -r -- ""
      print -r -- "# Updating Docker Containers via Watchtower"
      print -r -- ""
      local -a watchtower_mounts=(-v /var/run/docker.sock:/var/run/docker.sock)
      [[ -e /etc/localtime ]] && watchtower_mounts+=(-v /etc/localtime:/etc/localtime:ro)
      docker run --rm "${watchtower_mounts[@]}" nickfedor/watchtower:latest --run-once
      docker system prune -af
    fi
  fi

  if (( $+functions[omz] )); then
    print -r -- ""
    print -r -- "# Oh-My-ZSH"
    print -r -- ""
    omz update
  fi
}

clear_kubeconfig() {
  if [[ -z "$HOME" ]]; then
    print -u2 "clear_kubeconfig: HOME is not set"
    return 1
  fi

  rm -f -- "$HOME/.kube/config"

  if (( $+commands[kubectl] )); then
    kubectl config get-contexts
  fi
}

set_kubeconfig() {
  if [[ -z "$HOME" ]]; then
    print -u2 "set_kubeconfig: HOME is not set"
    return 1
  fi

  if (( ! $+commands[kubectl] )); then
    print -u2 "set_kubeconfig: kubectl not found"
    return 1
  fi

  if [[ ! -d "$HOME/.kube" ]]; then
    print -u2 "set_kubeconfig: directory not found: $HOME/.kube"
    return 1
  fi

  local -a files=("$HOME/.kube"/**/*.yaml(N.on))
  if (( $#files == 0 )); then
    print -u2 "set_kubeconfig: no .yaml files found in $HOME/.kube/"
    return 1
  fi

  local kubeconfig="${(j.:.)files}"
  local tmp_config
  tmp_config=$(mktemp "$HOME/.kube/config.XXXXXX") || return 1

  if KUBECONFIG="$kubeconfig" kubectl config view --flatten > "$tmp_config"; then
    chmod 600 "$tmp_config" && mv -f -- "$tmp_config" "$HOME/.kube/config"
  else
    rm -f -- "$tmp_config"
    print -u2 "set_kubeconfig: failed to flatten kubeconfig"
    return 1
  fi

  kubectl config get-contexts
}
