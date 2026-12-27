# =============================================================================
# Profiling (start) - measure zsh startup time when ZSH_DEBUGRC=1
# =============================================================================
if [ -n "${ZSH_DEBUGRC+1}" ]; then
    zmodload zsh/zprof
fi

# =============================================================================
# History Settings - configure shell history behavior when atuin is not available
# =============================================================================
if ! (( ${+commands[atuin]} )); then
    export HISTFILE="$XDG_STATE_HOME/zsh/history"
    export SAVEHIST=1000
    export HISTSIZE=999
    setopt share_history
    setopt hist_expire_dups_first
    setopt hist_ignore_dups
    setopt hist_verify
fi

# =============================================================================
# Aliases - command shortcuts for common operations
# =============================================================================
alias c="clear"
alias cat="bat -p"
if (( ${+commands[kubecolor]} )); then
    alias kubectl="kubecolor"
fi
alias v="nvim --listen \"/tmp/nvim-$USER-$TMUX_PANE.sock\""
alias vim="nvim --listen \"/tmp/nvim-$USER-$TMUX_PANE.sock\""
alias vimdiff="nvim --listen \"/tmp/nvim-$USER-$TMUX_PANE.sock\" -d"
alias ff="fzf --preview 'bat --style=numbers --color=always {}'"
alias :q="exit"
alias idokendo="tmux new-session -A -s idokendo"
alias zshprof="time ZSH_DEBUGRC=1 zsh -i -c exit"

setopt auto_cd

# =============================================================================
# Suffix Aliases - open files with default editor based on extension
# =============================================================================
alias -s md='$EDITOR'
alias -s go='$EDITOR'
alias -s rs='$EDITOR'
alias -s py='$EDITOR'

# =============================================================================
# Global Aliases - pipe and redirect shortcuts
# =============================================================================
alias -g NUL='&> /dev/null'

if (( ${+commands[wl-copy]} )); then
    alias -g CP='| wl-copy'
elif (( ${+commands[pbcopy]} )); then
    alias -g CP='| pbcopy'
fi

# =============================================================================
# Neovim File Picker - open a file selected with fzf-tmux
# =============================================================================
vv() {
    local file
    file=$(fd --type f --hidden --exclude .git | fzf-tmux -p --reverse) || return
    nvim --listen "/tmp/nvim-$USER-$TMUX_PANE.sock" -- "$file"
}

# Standard activation enables Mise's environment hook.
if (( ${+commands[mise]} )); then
    if mise_activation="$(mise activate zsh 2>/dev/null)"; then
        eval "$mise_activation" || true
    fi
    unset mise_activation
fi

# =============================================================================
# Zinit Plugin Manager - installation and initialization
# =============================================================================
if [ ! -d "$ZINIT_HOME" ]; then
    mkdir -p "$(dirname $ZINIT_HOME)"
    git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

source "${ZINIT_HOME}/zinit.zsh"

# =============================================================================
# Zinit Plugins - load syntax highlighting, completions, autosuggestions
# =============================================================================
zinit wait lucid for \
    zsh-users/zsh-syntax-highlighting \
    zsh-users/zsh-completions \
    zsh-users/zsh-autosuggestions \
    Aloxaf/fzf-tab \
    MichaelAquilina/zsh-autoswitch-virtualenv

zinit ice lucid as"program" pick"bin/git-dsf"
zinit load so-fancy/diff-so-fancy

# =============================================================================
# Zinit Snippets - Oh My Zsh plugin manager snippets
# =============================================================================
zinit snippet OMZP::aws
zinit snippet OMZP::command-not-found
zinit snippet OMZP::eza
zinit snippet OMZP::git
zinit snippet OMZP::kubectl
zinit snippet OMZP::terraform
zinit snippet OMZP::tmux
zinit snippet OMZP::uv

# =============================================================================
# Completion Initialization - setup autocompletions
# =============================================================================
autoload -Uz compinit
for dump in ~/.zcompdump(N.mh+24); do
    compinit
done
compinit -C

# =============================================================================
# Kubectl Completions - kubecolor integration for kubectl
# =============================================================================
if (( ${+commands[kubectl]} )); then
    source <(kubectl completion zsh)
    if (( ${+commands[kubecolor]} )); then
        compdef kubecolor=kubectl
    else
        compdef kubectl=kubectl
    fi
    # get pods' requests
    alias kgpr="kubectl get pods -o custom-columns='NAMESPACE:.metadata.namespace,POD:.metadata.name,CONTAINER:.spec.containers[*].name,CPU_REQUEST:.spec.containers[*].resources.requests.cpu,MEM_REQUEST:.spec.containers[*].resources.requests.memory'"
fi

# =============================================================================
# Helm Completions - chart value keys for --set
# =============================================================================
if (( ${+commands[helm]} )); then
    source <(helm completion zsh)
    source ~/.local/scripts/helmcomp.sh
fi

# =============================================================================
# Atuin Completions
# =============================================================================
if (( ${+commands[atuin]} )); then
    source <(atuin gen-completions --shell zsh)
fi

# =============================================================================
# Zinit Best Practices - replay commands and clean up
# =============================================================================
zinit cdreplay -q

# =============================================================================
# History Search Keybindings - search backward/forward with partial matches
# =============================================================================
bindkey '^k' history-search-backward
bindkey '^j' history-search-forward

# =============================================================================
# Completion Styling - configure completion menu appearance and behavior
# =============================================================================
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':completion:*:*:make:*:targets' call-command true
zstyle ':completion:*:*:make:*' tag-order 'targets'
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls $realpath'

# =============================================================================
# Additional Keybindings - editor, undo, and vi-mode bindings
# =============================================================================
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^x^e' edit-command-line

bindkey '^x^u' undo

bindkey -M viins '^B' backward-char
bindkey -M vicmd '^B' backward-char
bindkey -s '^xgc' 'gc -m ""\C-b'

# =============================================================================
# Tmux Session Widget - quick tmux session creation/attachment
# =============================================================================
tmux-session () { ~/.local/scripts/session.sh }
zle -N tmux-session
bindkey "^F" tmux-session

# =============================================================================
# Shell Enhancements - atuin history search
# =============================================================================
eval "$(atuin init zsh)"

# =============================================================================
# Starship.rs host-specific command timeout
# =============================================================================
() {
    export STARSHIP_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/starship.toml"
    [[ "$HOST" == "Idos-MacBook-Air.local" ]] || return

    local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/starship"
    local temp_config
    mkdir -p "$cache_dir" || return
    temp_config=$(mktemp "$cache_dir/config.XXXXXX") || return
    if sed 's/^command_timeout = .*/command_timeout = 10000/' "$STARSHIP_CONFIG" > "$temp_config" &&
        mv "$temp_config" "$cache_dir/starship.toml"; then
        export STARSHIP_CONFIG="$cache_dir/starship.toml"
    else
        rm -f "$temp_config"
    fi
}

eval "$(starship init zsh)"

# =============================================================================
# Startship.rs transient prompt
# =============================================================================
typeset -g _STARSHIP_FULL_PROMPT=$PROMPT
typeset -g _STARSHIP_FULL_RPROMPT=$RPROMPT

_starship_transient_prompt() {
    PROMPT="$(starship module character)"
    RPROMPT=
    zle .reset-prompt
}
zle -N zle-line-finish _starship_transient_prompt

_starship_restore_prompt() {
    PROMPT=$_STARSHIP_FULL_PROMPT
    RPROMPT=$_STARSHIP_FULL_RPROMPT
}
precmd_functions+=(_starship_restore_prompt)

# =============================================================================
# Profiling (end) - output timing when ZSH_DEBUGRC=1
# =============================================================================
if [ -n "${ZSH_DEBUGRC+1}" ]; then
    zprof
fi
