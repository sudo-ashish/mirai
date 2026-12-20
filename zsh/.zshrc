if command -v pokemon-colorscripts >/dev/null 2>&1; then
  pokemon-colorscripts -rn bulbasaur,charmander,squirtle,pikachu,mew,gengar,psyduck,lapras,giratina,darkrai --no-title
fi

# History
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000

setopt APPEND_HISTORY
setopt HIST_IGNORE_DUPS
setopt SHARE_HISTORY
setopt AUTO_CD
setopt INTERACTIVE_COMMENTS
setopt CORRECT

# Completion
autoload -Uz compinit
compinit

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'

# Custom aliases and functions
ZSH_CONFIG_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/mirai/zsh"

if [[ -f "$ZSH_CONFIG_DIR/aliases.zsh" ]]; then
  source "$ZSH_CONFIG_DIR/aliases.zsh"
fi
if [[ -f "$ZSH_CONFIG_DIR/functions.zsh" ]]; then
  source "$ZSH_CONFIG_DIR/functions.zsh"
fi

# Zoxide
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

# Autosuggestions
if [[ -f /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
fi

# Syntax highlighting (keep near the end)
if [[ -f /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi

# Minimal prompt
PROMPT='%F{green}>%f '
