if (( $+commands[k9s] )); then
  alias k9sr='k9s --readonly'
fi

if (( $+functions[alias-finder] )); then
  alias af='alias-finder -l'
fi

if (( $+commands[kubectx] )); then
  alias kctx='kubectx'
fi

if (( $+commands[mr] )); then
  alias mrup='mr -j10 -q up'
  alias mrst='mr -j10 -m status'
fi

if (( $+commands[scrcpy] )); then
  alias myscrcpy='scrcpy --stay-awake --turn-screen-off --video-codec=h265 --max-size=1920 --max-fps=60 --no-audio --keyboard=uhid'
fi
