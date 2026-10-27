function get_file_age_seconds() {
  local filename="$1"
  if [ -f "$filename" ]; then
    local current_time=$(date +%s)
    if [[ $(uname) == 'Darwin' ]]; then
      local last_modified=$(stat -f '%Sm' "$filename")
      local last_modified_epoch=$(date -j -f '%b %d %T %Y' $last_modified +%s)
    else
      local last_modified=$(stat -c "%Y" "$filename")
      local last_modified_epoch=$last_modified
    fi
    local age=$((current_time - last_modified_epoch))
    echo "$age"
  else
    echo "File not found or not a regular file"
  fi
}

wait_for_ssh() {
    local target="$1"

    echo "Waiting for SSH on ${target}..."

    until ssh -o ConnectTimeout=3 -o BatchMode=yes "$target" true 2>/dev/null; do
        echo "Host unreachable, retrying in 5s..."
        sleep 5
    done

    echo "Host ready. Connecting..."

    # Force TTY allocation (-t) if a remote command is passed
    if [ "$#" -gt 1 ]; then
        ssh -t "$@"
    else
        ssh "$@"
    fi
}

function updateme {

  unameOut="$(uname -s)"
  case "${unameOut}" in
    Linux*)     machine=Linux;;
    Darwin*)    machine=Mac;;
    CYGWIN*)    machine=Cygwin;;
    MINGW*)     machine=MinGw;;
    *)          machine="UNKNOWN:${unameOut}"
  esac

  echo
  echo "# Updating configs, repos and tools"
  echo

  vcsh pull

  vim +PlugUpgrade +PlugUpdate +qall

  if [[ -f $ZSH_CUSTOM/.mrconfig ]] ; then
    mr -j10 -m -c $ZSH_CUSTOM/.mrconfig up
  fi

  if [[ -f $HOME/.src/.mrconfig ]] ; then
    mr -j10 -m -c $HOME/.src/.mrconfig up
  fi

  if [[ -f $HOME/.bin/vcsh ]] ; then
    curl -fsLS https://github.com/RichiH/vcsh/releases/latest/download/vcsh-standalone.sh > $HOME/.bin/vcsh
    chmod +x $HOME/.bin/vcsh
  fi

  echo
  echo "# Running update commands for ${machine}"
  echo

  if [[ ${machine} == "Mac" ]] ; then
    brew update
    brew upgrade

    if command -v asdf &> /dev/null; then
      asdf plugin update --all
    fi

    if command -v gcloud &> /dev/null; then
      gcloud components update -q
    fi
  fi

  if [[ ${machine} == "Linux" ]] ; then
    sudo apt update
    sudo apt dist-upgrade -y
    sudo apt autoremove -y
    sudo apt autoclean

    if command -v docker &> /dev/null && docker ps &> /dev/null ; then
      echo
      echo "# Updating Docker Containers via Watchtower"
      echo
      docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v /etc/localtime:/etc/localtime:ro nickfedor/watchtower:latest --run-once 2>&1
      docker system prune -af --volumes
    fi

  fi

  echo
  echo "# Oh-My-ZSH"
  echo

  omz update -y

}

clear_kubeconfig() {
  if [ -n "$HOME" ]; then
    # delete any existing ~/.kube/config
    find "$HOME/.kube" -maxdepth 1 -type f -name config -print0 | xargs -0 rm --

    # show currently available contexts (should be empty)
    kubectl config get-contexts
  fi
}

set_kubeconfig() {
  if [ -n "$HOME" ]; then
    # delete any existing ~/.kube/config
    find "$HOME/.kube" -maxdepth 1 -type f -name config -print0 | xargs -0 rm --

    # concat the new ~/.kube/config from yaml files
    local KUBECONFIG=$(find "$HOME/.kube" -type f -name '*.yaml' | sort | tr '\n' ':' | sed 's/:$//')
    if [ -z "$KUBECONFIG" ]; then
      echo "No .yaml files found in $HOME/.kube/"
      return 1
    fi
    KUBECONFIG=$(find "$HOME/.kube" -type f -name '*.yaml' | sort | tr '\n' ':' | sed 's/:$//') kubectl config view --flatten > "$HOME/.kube/config"

    # show currently available contexts (should contain the contexts from the yaml files)
    kubectl config get-contexts
  fi
}
