# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="ys"

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
plugins=(
  copypath
  copyfile
  copybuffer
  docker
  docker-compose
  fast-syntax-highlighting
  fzf
  git
  golang
  kubectl
  node
  rust
  terraform
  zsh-autosuggestions
)

typeset -U path PATH fpath FPATH

source "$ZSH/oh-my-zsh.sh"

add_to_path() {
    local prioritize=false
    local directory
    local entry
    local -a remaining_entries=()

    if [[ "${1-}" == "--prioritize" ]]; then
        prioritize=true
        shift
    fi

    if (( $# != 1 )) || [[ -z "$1" || "$1" == *:* ]]; then
        print -u2 "Usage: add_to_path [--prioritize] DIRECTORY"
        return 1
    fi

    directory="$1"

    for entry in "${path[@]}"; do
        if [[ "$entry" == "$directory" ]]; then
            if [[ "$prioritize" == false ]]; then
                return 0
            fi
        else
            remaining_entries+=("$entry")
        fi
    done

    if [[ "$prioritize" == true ]]; then
        path=("$directory" "${remaining_entries[@]}")
    else
        path+=("$directory")
    fi

    export PATH
}

# PATH setup
add_to_path --prioritize "$HOME/.local/bin"
add_to_path "$HOME/bin"
[[ -d "$HOME/.cargo/bin" ]] && add_to_path "$HOME/.cargo/bin"
[[ -d "$HOME/.rbenv/bin" ]] && add_to_path "$HOME/.rbenv/bin"
[[ -d "/usr/local/go/bin" ]] && add_to_path "/usr/local/go/bin"
[[ -d "$HOME/go/bin" ]] && add_to_path "$HOME/go/bin"
[[ -d "$HOME/.swiftly/bin" ]] && add_to_path "$HOME/.swiftly/bin"

# Editor configuration
export EDITOR='nvim'
export VISUAL='nvim'

# Clipboard helpers for macOS muscle memory (Wayland first, X11 fallback)
if (( $+commands[wl-copy] )); then
  alias pbcopy="wl-copy"
  alias pbpaste="wl-paste"
elif (( $+commands[xclip] )); then
  alias pbcopy="xclip -selection clipboard"
  alias pbpaste="xclip -selection clipboard -o"
fi

# Functions
function clean-containers() {
  docker rm $(docker ps -a -q)
}

function clean-images() {
  docker rmi $(docker images -q)
}

function curl-from-github-and-save() {
  if [ $# -eq 0 ]; then
    echo "Get raw files from GitHub and store them with the same name as the URL."
    echo "Usage: curl-from-github-and-save user/repository/branch/filename"
    return 1
  fi

  curl -OJ "https://raw.githubusercontent.com/$1"
}

function curl-pipe-to-jq() {
  output=$(curl -vs "$@" 2>&1)
  curl_command_exit_code=$?

  if [ $curl_command_exit_code -ne 0 ]; then
    printf '%s\n' "$output"
  else
    response_code=$(printf '%s' "$output" | sed -En 's/< HTTP\/(.*) ([1-5][0-9]{2}) (.*)/\2/ p')
    response_text=$(printf '%s' "$output" | sed -En 's/< HTTP\/(.*) ([1-5][0-9]{2}) (.*)/\3/ p')

    if [[ $response_code == "200" ]]; then
      json_body=$(printf '%s' "$output" | sed -En 's/(\{.*\})/\1/ p')

      printf '%s' "$json_body" | jq
    else
      printf '%s %s\n' "$response_code" "$response_text"
    fi
  fi
}

function go-doc-piped-to-less() {
  output=$(go doc "$@")
  go_doc_exit_code=$?

  if [ $go_doc_exit_code -ne 0 ]; then
    printf '%s' "$output"
  else
    printf '%s' "$output" | less
  fi
}

function uuidgen() {
  /usr/bin/uuidgen | awk '{print tolower($0)}'
}

function generate-uuids() {
  if [ $# -eq 0 ]; then
    uuidgen
    return 0
  fi

  if (( $1 <= 1 )); then
    uuidgen
    return 0
  fi

  for i in {1..$1}; do /usr/bin/uuidgen; done | awk '{print tolower($0)}'
}

qr() {
  if [[ $# -ne 1 ]]; then
    print -u2 "usage: qr <url>"
    return 2
  fi

  # qrenco.de reads the text from the request path, so characters like
  # ?, &, #, and / in the URL have to be percent-encoded first.
  local LC_ALL=C encoded="" char
  local input=$1
  for (( i = 1; i <= ${#input}; i++ )); do
    char=${input[i]}
    if [[ $char == [A-Za-z0-9.~_-] ]]; then
      encoded+=$char
    else
      encoded+=$(printf '%%%02X' "'$char")
    fi
  done

  curl --fail --silent --show-error "https://qrenco.de/$encoded"
}

# Aliases
alias zshconfig="nvim ~/.zshrc"
alias omzconfig="nvim $ZSH"
alias vimconfig="nvim ~/.vimrc"
alias nvimconfig="nvim ~/.config/nvim/init.vim"
alias tmuxconfig="nvim ~/.tmux.conf"
alias ghosttyconfig="nvim ~/.config/ghostty/config.ghostty"
alias playground="~/playground"
alias reload="exec zsh"
alias serve-pwd="python3 -m http.server"

alias gai="git add -i"
alias gms="git merge --squash"
alias gaom="git ls-files --modified | xargs git add"
alias gfsd="git file-size-diff"

alias tmux="tmux -2"
alias tmuxa="tmux attach -t"
alias tmuxn="tmux new -s"
alias tmuxk="tmux kill-session -t"
alias tmuxl="tmux ls"

alias c="clear"
(( $+commands[fdfind] && ! $+commands[fd] )) && alias fd="fdfind"
if (( $+commands[eza] )); then
  alias l="eza -abhHlS"
  alias llg="eza -abhHlS --git --icons"
else
  alias l="ls -la --color=auto"
  alias llg="ls -la --color=auto"
fi
alias tree="tree -CF"
alias t="tree"
alias weather="curl http://v2.wttr.in/"
alias dadjoke="curl -H 'Accept: text/plain' https://icanhazdadjoke.com"

alias sourcream="source ~/.zshrc"
alias sloc="git ls-files | xargs wc -l"
alias gcurl="curl-from-github-and-save"
alias jqcurl="curl-pipe-to-jq"
alias get-sandbox-account="aws --profile sandbox sts get-caller-identity | jq -r '.Account'"
alias copy-sandbox-account="aws --profile sandbox sts get-caller-identity | jq -jr '.Account' | pbcopy"

alias getuuid="generate-uuids"
alias getuuids="generate-uuids"

alias now-in-unix="node -p 'Date.now()'"
alias unixnow="now-in-unix"
alias sanctum="if [[ -z \$VIRTUAL_ENV ]] || (( ! \$+functions[deactivate] )); then source .venv/bin/activate; fi"
alias dispel="if [[ -n \$VIRTUAL_ENV ]] && (( \$+functions[deactivate] )); then deactivate; fi"

# Other exports
export DISABLE_TELEMETRY=1
export DO_NOT_TRACK=1

# Optional tool initializers (guarded so fresh installs don't error)
(( $+commands[rbenv] )) && eval "$(rbenv init - zsh)"
[[ -x "$HOME/.local/bin/mise" ]] && eval "$("$HOME/.local/bin/mise" activate zsh)"
(( $+commands[fzf] )) && source <(fzf --zsh)
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

# Disable AWS CLI pager
export AWS_PAGER=""
