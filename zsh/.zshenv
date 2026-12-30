# Keep the completion cache valid across nested shells before /etc/zshrc runs compinit.
typeset -U fpath FPATH

export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_WORK="$HOME/Work"

export AWS_SSO_CONFIG="$XDG_CONFIG_HOME/aws-sso/config.yaml"
export AWS_CONFIG_FILE="$XDG_CONFIG_HOME/aws/config"
export AWS_SHARED_CREDENTIALS_FILE="$XDG_CONFIG_HOME/aws/credentials"
export CARGO_HOME="$XDG_DATA_HOME/cargo"
export DOCKER_CONFIG="$XDG_CONFIG_HOME/docker"
export GNUPGHOME="$XDG_DATA_HOME/gnupg"
export GOPATH="$XDG_DATA_HOME/go"
export LESSHISTFILE="$XDG_STATE_HOME/less/history"
export NODE_REPL_HISTORY="$XDG_DATA_HOME/node_repl_history"
export NPM_CONFIG_CACHE="$XDG_CACHE_HOME"/npm
export NPM_CONFIG_INIT_MODULE="$XDG_CONFIG_HOME"/npm/config/npm-init.js
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export OPAMROOT="$XDG_DATA_HOME/opam"
export PATH="${KREW_ROOT:-$HOME/.krew}/bin:/usr/local/opt/gnu-sed/libexec/gnubin:$CARGO_HOME/bin:$GOPATH/bin:$HOME/.local/bin:$HOME/.opencode/bin:$PATH"
case "$(uname -s)" in
    Darwin*) unset XDG_RUNTIME_DIR; export PATH="$PATH:/opt/homebrew/bin";;
    Linux*) export XDG_RUNTIME_DIR="/run/user/$UID"; export PULSE_SERVER="unix:$XDG_RUNTIME_DIR/pulse/native";;
esac
export PSQL_HISTORY="$XDG_DATA_HOME/psql_history"
export PYTHONPATH="$PYTHONPATH:$(pwd)"
export REDISCLI_HISTFILE="$XDG_DATA_HOME/redis/rediscli_history"
export RUSTUP_HOME="$XDG_DATA_HOME/rustup"
export SQLITE_HISTORY="$XDG_CACHE_HOME/sqlite_history"
export ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

export EDITOR="nvim"
export FCEDIT="nvim"
export KUBE_EDITOR="nvim"
