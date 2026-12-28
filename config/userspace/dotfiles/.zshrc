# fastfetch runs BEFORE p10k's instant prompt starts capturing console output,
# so it renders normally without triggering the "console output detected" warning.
[[ -z $NVIM ]] && fastfetch
#~/.config/scripts/splash.sh
# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# --- history ---
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE

# --- completion (full scan max once/day, otherwise load compiled dump) ---
autoload -Uz compinit
zcompdump_stale=(~/.zcompdump(N.mh+24))
if (( ${#zcompdump_stale} )) || [[ ! -f ~/.zcompdump ]]; then
  compinit -d ~/.zcompdump
else
  compinit -C -d ~/.zcompdump
fi
unset zcompdump_stale
[[ ~/.zcompdump.zwc -nt ~/.zcompdump ]] || zcompile ~/.zcompdump
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'

source /etc/profiles/per-user/kaushik/share/zsh-autosuggestions/zsh-autosuggestions.zsh

eval "$(zsh-patina activate)"

alias clearcache="sudo sync && echo 3 | sudo tee /proc/sys/vm/drop_caches"

alias ls='eza --icons=always --group-directories-first --color=always'
alias ll='eza -lh --icons=always --group-directories-first --git --color-scale-mode=gradient'
alias la='eza -lah --icons=always --group-directories-first --git --color-scale-mode=gradient'
alias lt='eza --tree --level=2 --icons=always --group-directories-first'

source /etc/profiles/per-user/kaushik/share/zsh-powerlevel10k/powerlevel10k.zsh-theme
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

export EDITOR="nvim"
export PATH="/home/kaushik/.local/bin:$PATH"
bindkey -e
eval "$(fzf --zsh)"

if [[ -n "$KITTY_INSTALLATION_DIR" && -r "$KITTY_INSTALLATION_DIR/shell-integration/zsh/kitty.zsh" ]]; then
  source "$KITTY_INSTALLATION_DIR/shell-integration/zsh/kitty.zsh"
fi
