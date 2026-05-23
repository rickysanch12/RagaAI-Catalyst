#!/usr/bin/env bash
# =============================================================================
# 02-shell-env.sh — Shell Environment Setup
# WSL2 Ubuntu Developer Environment Bootstrap
# Installs Zsh, Oh My Zsh, Powerlevel10k, plugins, Starship, modern CLI tools,
# writes ~/.zshrc and ~/.tmux.conf, and creates ~/scripts/update-all.sh
# =============================================================================

set -euo pipefail
IFS=$'\n\t'

# ---------------------------------------------------------------------------
# Colored logging helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${RESET}  $*"; }
log_ok()      { echo -e "${GREEN}[✔]${RESET}    $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
log_error()   { echo -e "${RED}[✘]${RESET}    $*" >&2; }
log_section() {
    echo -e "\n${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}"
    echo -e "${BOLD}${CYAN}  $*${RESET}"
    echo -e "${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}\n"
}

# ---------------------------------------------------------------------------
# Error trap
# ---------------------------------------------------------------------------
trap 'log_error "Script failed at line ${LINENO}. Exit code: $?"; exit 1' ERR

# ---------------------------------------------------------------------------
# Determine target user (works whether called as sudo or as root)
# ---------------------------------------------------------------------------
if [[ $EUID -eq 0 ]]; then
    TARGET_USER="${SUDO_USER:-root}"
else
    TARGET_USER="$USER"
fi
TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)

# Helper: run a command as the target user (not root)
run_as_user() {
    if [[ $EUID -eq 0 ]]; then
        sudo -u "$TARGET_USER" env HOME="$TARGET_HOME" "$@"
    else
        "$@"
    fi
}

export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# 1. Install Zsh and set as default shell
# ---------------------------------------------------------------------------
log_section "1 · Installing Zsh"

if command -v zsh &>/dev/null; then
    log_ok "Zsh already installed: $(zsh --version)"
else
    if [[ $EUID -eq 0 ]]; then
        apt-get install -y -qq zsh
    else
        sudo apt-get install -y -qq zsh
    fi
    log_ok "Zsh installed."
fi

ZSH_BIN=$(command -v zsh)
CURRENT_SHELL=$(getent passwd "$TARGET_USER" | cut -d: -f7)

if [[ "$CURRENT_SHELL" != "$ZSH_BIN" ]]; then
    log_info "Setting Zsh as default shell for ${TARGET_USER} …"
    # Add to /etc/shells if needed
    grep -qxF "$ZSH_BIN" /etc/shells 2>/dev/null || {
        if [[ $EUID -eq 0 ]]; then
            echo "$ZSH_BIN" >> /etc/shells
        else
            echo "$ZSH_BIN" | sudo tee -a /etc/shells
        fi
    }
    if [[ $EUID -eq 0 ]]; then
        chsh -s "$ZSH_BIN" "$TARGET_USER"
    else
        chsh -s "$ZSH_BIN"
    fi
    log_ok "Default shell changed to Zsh for ${TARGET_USER}."
else
    log_ok "Zsh is already the default shell."
fi

# ---------------------------------------------------------------------------
# 2. Install Oh My Zsh (unattended)
# ---------------------------------------------------------------------------
log_section "2 · Installing Oh My Zsh"

OMZ_DIR="$TARGET_HOME/.oh-my-zsh"

if [[ -d "$OMZ_DIR" ]]; then
    log_ok "Oh My Zsh already installed at ${OMZ_DIR}."
else
    log_info "Installing Oh My Zsh …"
    run_as_user env \
        RUNZSH=no \
        CHSH=no \
        KEEP_ZSHRC=yes \
        sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    log_ok "Oh My Zsh installed."
fi

# ---------------------------------------------------------------------------
# 3. Install Powerlevel10k theme
# ---------------------------------------------------------------------------
log_section "3 · Installing Powerlevel10k"

P10K_DIR="${ZSH_CUSTOM:-$OMZ_DIR/custom}/themes/powerlevel10k"
if [[ -d "$P10K_DIR" ]]; then
    log_ok "Powerlevel10k already installed."
else
    log_info "Cloning Powerlevel10k …"
    run_as_user git clone --depth=1 \
        https://github.com/romkatv/powerlevel10k.git \
        "$P10K_DIR"
    log_ok "Powerlevel10k installed."
fi

# ---------------------------------------------------------------------------
# 4. Install Zsh Plugins
# ---------------------------------------------------------------------------
log_section "4 · Installing Zsh Plugins"

PLUGINS_DIR="${ZSH_CUSTOM:-$OMZ_DIR/custom}/plugins"
run_as_user mkdir -p "$PLUGINS_DIR"

install_zsh_plugin() {
    local name="$1"
    local repo="$2"
    local dest="$PLUGINS_DIR/$name"
    if [[ -d "$dest" ]]; then
        log_ok "  Plugin already installed: $name"
    else
        log_info "  Installing plugin: $name …"
        run_as_user git clone --depth=1 "$repo" "$dest"
        log_ok "  Installed: $name"
    fi
}

install_zsh_plugin "zsh-autosuggestions" \
    "https://github.com/zsh-users/zsh-autosuggestions"

install_zsh_plugin "zsh-syntax-highlighting" \
    "https://github.com/zsh-users/zsh-syntax-highlighting"

install_zsh_plugin "zsh-history-substring-search" \
    "https://github.com/zsh-users/zsh-history-substring-search"

install_zsh_plugin "fzf-tab" \
    "https://github.com/Aloxaf/fzf-tab"

log_ok "All Zsh plugins installed."

# ---------------------------------------------------------------------------
# 5. Install Starship prompt
# ---------------------------------------------------------------------------
log_section "5 · Installing Starship Prompt"

if command -v starship &>/dev/null; then
    log_ok "Starship already installed: $(starship --version | head -1)"
else
    log_info "Installing Starship …"
    run_as_user sh -c "$(curl -fsSL https://starship.rs/install.sh)" -- --yes
    log_ok "Starship installed."
fi

# ---------------------------------------------------------------------------
# 6. Install Modern CLI Tools
# ---------------------------------------------------------------------------
log_section "6 · Installing Modern CLI Tools"

install_apt_pkg() {
    local pkg="$1"
    if dpkg -s "$pkg" &>/dev/null; then
        log_ok "  Already installed (apt): $pkg"
        return
    fi
    log_info "  Installing (apt): $pkg …"
    if [[ $EUID -eq 0 ]]; then
        apt-get install -y -qq "$pkg" 2>/dev/null && log_ok "  Installed: $pkg" || log_warn "  Could not install: $pkg"
    else
        sudo apt-get install -y -qq "$pkg" 2>/dev/null && log_ok "  Installed: $pkg" || log_warn "  Could not install: $pkg"
    fi
}

# fzf — fuzzy finder
install_apt_pkg fzf

# ripgrep
install_apt_pkg ripgrep

# bat — cat with syntax highlighting (installed as batcat on Ubuntu)
install_apt_pkg bat

# fd-find — fast find alternative
install_apt_pkg fd-find

# eza — modern ls replacement (may be in newer Ubuntu repos)
if ! command -v eza &>/dev/null && ! dpkg -s eza &>/dev/null; then
    log_info "  Installing eza via apt (or fallback) …"
    if [[ $EUID -eq 0 ]]; then
        apt-get install -y -qq eza 2>/dev/null || true
    else
        sudo apt-get install -y -qq eza 2>/dev/null || true
    fi
    # Fallback: exa (older name)
    if ! command -v eza &>/dev/null; then
        install_apt_pkg exa
    fi
    command -v eza &>/dev/null && log_ok "  Installed: eza" || log_warn "  eza/exa not available via apt — install manually"
else
    log_ok "  Already installed: eza"
fi

# zoxide — smarter cd
if ! command -v zoxide &>/dev/null; then
    log_info "  Installing zoxide …"
    run_as_user sh -c "$(curl -fsSL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh)" 2>/dev/null \
        && log_ok "  Installed: zoxide" \
        || install_apt_pkg zoxide
else
    log_ok "  Already installed: zoxide"
fi

# delta — git diff pager
if ! command -v delta &>/dev/null; then
    log_info "  Installing git-delta …"
    DELTA_VER=$(curl -s https://api.github.com/repos/dandavison/delta/releases/latest \
        | jq -r '.tag_name' 2>/dev/null || echo "0.17.0")
    DELTA_DEB="git-delta_${DELTA_VER}_amd64.deb"
    DELTA_URL="https://github.com/dandavison/delta/releases/download/${DELTA_VER}/${DELTA_DEB}"
    TMP_DEB="/tmp/${DELTA_DEB}"
    if curl -fsSL "$DELTA_URL" -o "$TMP_DEB" 2>/dev/null; then
        if [[ $EUID -eq 0 ]]; then
            dpkg -i "$TMP_DEB" 2>/dev/null && log_ok "  Installed: git-delta" || log_warn "  git-delta install failed"
        else
            sudo dpkg -i "$TMP_DEB" 2>/dev/null && log_ok "  Installed: git-delta" || log_warn "  git-delta install failed"
        fi
        rm -f "$TMP_DEB"
    else
        log_warn "  Could not download git-delta"
    fi
else
    log_ok "  Already installed: delta ($(delta --version))"
fi

# lazygit
if ! command -v lazygit &>/dev/null; then
    log_info "  Installing lazygit …"
    LAZYGIT_VER=$(curl -s https://api.github.com/repos/jesseduffield/lazygit/releases/latest \
        | jq -r '.tag_name' 2>/dev/null | tr -d 'v' || echo "0.41.0")
    LAZYGIT_TAR="lazygit_${LAZYGIT_VER}_Linux_x86_64.tar.gz"
    LAZYGIT_URL="https://github.com/jesseduffield/lazygit/releases/latest/download/${LAZYGIT_TAR}"
    if curl -fsSL "$LAZYGIT_URL" -o "/tmp/${LAZYGIT_TAR}" 2>/dev/null; then
        tar -xzf "/tmp/${LAZYGIT_TAR}" -C /tmp lazygit
        if [[ $EUID -eq 0 ]]; then
            install /tmp/lazygit /usr/local/bin/lazygit
        else
            sudo install /tmp/lazygit /usr/local/bin/lazygit
        fi
        rm -f "/tmp/${LAZYGIT_TAR}" /tmp/lazygit
        log_ok "  Installed: lazygit"
    else
        log_warn "  Could not download lazygit"
    fi
else
    log_ok "  Already installed: lazygit"
fi

# tig — terminal git browser
install_apt_pkg tig

# tmux (may already be installed from 01-system-base.sh)
install_apt_pkg tmux

log_ok "Modern CLI tools setup complete."

# ---------------------------------------------------------------------------
# 7. Write ~/.zshrc
# ---------------------------------------------------------------------------
log_section "7 · Writing ~/.zshrc"

# Backup existing
if [[ -f "$TARGET_HOME/.zshrc" ]]; then
    cp "$TARGET_HOME/.zshrc" "$TARGET_HOME/.zshrc.bak.$(date +%Y%m%d%H%M%S)"
    log_info "Backed up existing .zshrc"
fi

cat > "$TARGET_HOME/.zshrc" << 'ZSHRC_EOF'
# =============================================================================
# ~/.zshrc — WSL2 Developer Shell Configuration
# =============================================================================

# ---------------------------------------------------------------------------
# Oh My Zsh core
# ---------------------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"

# Theme: use Powerlevel10k if installed, else agnoster
if [[ -d "${ZSH_CUSTOM:-$ZSH/custom}/themes/powerlevel10k" ]]; then
    ZSH_THEME="powerlevel10k/powerlevel10k"
else
    ZSH_THEME="agnoster"
fi

# ---------------------------------------------------------------------------
# Oh My Zsh plugins
# ---------------------------------------------------------------------------
plugins=(
    git
    docker
    docker-compose
    npm
    python
    rust
    golang
    fzf
    zoxide
    zsh-autosuggestions
    zsh-syntax-highlighting
    zsh-history-substring-search
    fzf-tab
    sudo
    colored-man-pages
    command-not-found
    extract
    z
)

source "$ZSH/oh-my-zsh.sh"

# Powerlevel10k instant prompt (must stay near top of .zshrc)
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
    source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Load p10k config if present
[[ -f "$HOME/.p10k.zsh" ]] && source "$HOME/.p10k.zsh"

# Starship (alternative prompt — comment out ZSH_THEME above and enable this)
# eval "$(starship init zsh)"

# ---------------------------------------------------------------------------
# PATH — comprehensive tool paths
# ---------------------------------------------------------------------------
# User bin
export PATH="$HOME/bin:$HOME/.local/bin:$PATH"

# pyenv
export PYENV_ROOT="$HOME/.pyenv"
[[ -d "$PYENV_ROOT/bin" ]] && export PATH="$PYENV_ROOT/bin:$PATH"
command -v pyenv &>/dev/null && eval "$(pyenv init --path)" && eval "$(pyenv init -)"

# nvm / Node.js
export NVM_DIR="$HOME/.nvm"
[[ -s "$NVM_DIR/nvm.sh" ]] && source "$NVM_DIR/nvm.sh"
[[ -s "$NVM_DIR/bash_completion" ]] && source "$NVM_DIR/bash_completion"

# Rust / Cargo
[[ -f "$HOME/.cargo/env" ]] && source "$HOME/.cargo/env"
export PATH="$HOME/.cargo/bin:$PATH"

# Go
export GOPATH="$HOME/go"
export GOROOT="/usr/local/go"
[[ -d "$GOROOT/bin" ]] && export PATH="$GOROOT/bin:$PATH"
[[ -d "$GOPATH/bin" ]] && export PATH="$GOPATH/bin:$PATH"

# rbenv / Ruby
export RBENV_ROOT="$HOME/.rbenv"
[[ -d "$RBENV_ROOT/bin" ]] && export PATH="$RBENV_ROOT/bin:$PATH"
command -v rbenv &>/dev/null && eval "$(rbenv init - zsh)"

# Bun
export BUN_INSTALL="$HOME/.bun"
[[ -d "$BUN_INSTALL/bin" ]] && export PATH="$BUN_INSTALL/bin:$PATH"
[[ -s "$BUN_INSTALL/_bun" ]] && source "$BUN_INSTALL/_bun"

# pipx
export PATH="$HOME/.local/bin:$PATH"

# pnpm
export PNPM_HOME="$HOME/.local/share/pnpm"
[[ -d "$PNPM_HOME" ]] && export PATH="$PNPM_HOME:$PATH"

# Scripts
export PATH="$HOME/scripts:$PATH"

# ---------------------------------------------------------------------------
# History
# ---------------------------------------------------------------------------
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000
setopt EXTENDED_HISTORY          # save timestamps
setopt HIST_EXPIRE_DUPS_FIRST    # expire duplicates first
setopt HIST_IGNORE_DUPS          # no consecutive duplicates
setopt HIST_IGNORE_SPACE         # ignore commands starting with space
setopt HIST_VERIFY               # verify before executing !! etc.
setopt SHARE_HISTORY             # share history across sessions
setopt INC_APPEND_HISTORY        # append immediately

# ---------------------------------------------------------------------------
# General options
# ---------------------------------------------------------------------------
setopt AUTO_CD              # cd by typing directory name
setopt CORRECT              # command spell correction
setopt INTERACTIVE_COMMENTS # allow # in interactive shells
setopt GLOB_DOTS            # include dotfiles in globs
unsetopt BEEP               # no terminal bell

# ---------------------------------------------------------------------------
# Completion
# ---------------------------------------------------------------------------
autoload -Uz compinit && compinit -C
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}' # case-insensitive
zstyle ':completion:*:descriptions' format '%F{yellow}-- %d --%f'

# ---------------------------------------------------------------------------
# Key bindings
# ---------------------------------------------------------------------------
bindkey -e
bindkey '^[[A' history-substring-search-up   2>/dev/null || true
bindkey '^[[B' history-substring-search-down 2>/dev/null || true
bindkey '^R' fzf-history-widget              2>/dev/null || true

# ---------------------------------------------------------------------------
# Environment variables
# ---------------------------------------------------------------------------
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8
export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="less"
export LESS="-R"
export MANPAGER="sh -c 'col -bx | bat -l man -p'" 2>/dev/null || export MANPAGER="less"
export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git 2>/dev/null || find . -type f'
export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border --preview "bat --style=numbers --color=always {} 2>/dev/null || cat {}"'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export BAT_THEME="TwoDark"

# ---------------------------------------------------------------------------
# Tool initialisation
# ---------------------------------------------------------------------------
# zoxide (smarter cd)
command -v zoxide &>/dev/null && eval "$(zoxide init zsh)"

# fzf key bindings & completions
[[ -f /usr/share/doc/fzf/examples/key-bindings.zsh ]] && \
    source /usr/share/doc/fzf/examples/key-bindings.zsh
[[ -f /usr/share/doc/fzf/examples/completion.zsh ]] && \
    source /usr/share/doc/fzf/examples/completion.zsh

# ---------------------------------------------------------------------------
# Aliases — Git
# ---------------------------------------------------------------------------
alias gs='git status'
alias ga='git add'
alias gaa='git add --all'
alias gc='git commit'
alias gca='git commit --amend'
alias gp='git push'
alias gpf='git push --force-with-lease'
alias gl='git log --oneline --graph --decorate --all'
alias gd='git diff'
alias gds='git diff --staged'
alias gco='git checkout'
alias gb='git branch -vv'
alias gba='git branch -a'
alias gst='git stash'
alias gstp='git stash pop'
alias gf='git fetch --all --prune'
alias grb='git rebase'
alias gri='git rebase -i'
alias gcp='git cherry-pick'
alias gtag='git tag -l | sort -V'

# ---------------------------------------------------------------------------
# Aliases — AI tools
# ---------------------------------------------------------------------------
alias ai='claude'
alias cx='claude'
alias bb='blackbox'
alias bblab='blackbox_lab'

# ---------------------------------------------------------------------------
# Aliases — Python / dev
# ---------------------------------------------------------------------------
alias py='python3'
alias python='python3'
alias pip='pip3'
alias venv='python3 -m venv .venv && source .venv/bin/activate'
alias activate='source .venv/bin/activate'
alias ipy='ipython'

# ---------------------------------------------------------------------------
# Aliases — Node / npm
# ---------------------------------------------------------------------------
alias ni='npm install'
alias nr='npm run'
alias nrd='npm run dev'
alias nrb='npm run build'
alias serve='npx serve .'
alias pn='pnpm'

# ---------------------------------------------------------------------------
# Aliases — Navigation
# ---------------------------------------------------------------------------
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias ~='cd ~'
alias -- -='cd -'
alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
alias l='ls --color=auto'

# Use eza/exa if available
if command -v eza &>/dev/null; then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -lah --icons --group-directories-first --git'
    alias la='eza -a --icons --group-directories-first'
    alias lt='eza --tree --icons'
elif command -v exa &>/dev/null; then
    alias ls='exa --icons --group-directories-first'
    alias ll='exa -lah --icons --group-directories-first --git'
fi

# bat alias (Ubuntu installs as batcat)
if command -v batcat &>/dev/null && ! command -v bat &>/dev/null; then
    alias bat='batcat'
fi
alias cat='bat --paging=never 2>/dev/null || cat'

# fd alias (Ubuntu installs as fdfind)
command -v fdfind &>/dev/null && ! command -v fd &>/dev/null && alias fd='fdfind'

# ---------------------------------------------------------------------------
# Aliases — Docker
# ---------------------------------------------------------------------------
alias dk='docker'
alias dkc='docker compose'
alias dkps='docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
alias dkpsa='docker ps -a --format "table {{.Names}}\t{{.Image}}\t{{.Status}}"'
alias dki='docker images'
alias dkrm='docker rm'
alias dkrmi='docker rmi'
alias dklog='docker logs -f'
alias dkexec='docker exec -it'
alias dkstop='docker stop $(docker ps -q)'

# ---------------------------------------------------------------------------
# Aliases — System
# ---------------------------------------------------------------------------
alias ports='ss -tulnp'
alias myip='curl -s https://ipinfo.io/ip; echo'
alias localip="ip route get 1 | awk '{print \$7}' | head -1"
alias update='sudo apt-get update && sudo apt-get upgrade -y && sudo apt-get autoremove -y'
alias sysinfo='uname -a && lsb_release -a 2>/dev/null'
alias df='df -h'
alias du='du -h'
alias free='free -h'
alias ps='ps aux'
alias top='btop 2>/dev/null || htop'
alias reload='source ~/.zshrc && echo "Shell reloaded."'
alias path='echo $PATH | tr : "\n"'

# ---------------------------------------------------------------------------
# Aliases — Trading / QuantFi
# ---------------------------------------------------------------------------
alias trade='cd ~/trading'
alias bt='cd ~/trading && python3 -m backtesting'
alias freqtrade='cd ~/trading && freqtrade'

# ---------------------------------------------------------------------------
# Aliases — Security
# ---------------------------------------------------------------------------
alias sec='cd ~/security'
alias scan='nmap -sV -sC'
alias sping='nmap -sn'

# ---------------------------------------------------------------------------
# Functions
# ---------------------------------------------------------------------------

# mkcd — make dir and cd into it
mkcd() {
    mkdir -p "$1" && cd "$1" || return 1
}

# extract — universal archive extractor
extract() {
    if [[ -z "$1" ]]; then
        echo "Usage: extract <file>"
        return 1
    fi
    local file="$1"
    if [[ ! -f "$file" ]]; then
        echo "'$file' is not a valid file"
        return 1
    fi
    case "$file" in
        *.tar.bz2)   tar xjf "$file"   ;;
        *.tar.gz)    tar xzf "$file"   ;;
        *.tar.xz)    tar xJf "$file"   ;;
        *.tar.zst)   tar --zstd -xf "$file" ;;
        *.tar)       tar xf  "$file"   ;;
        *.bz2)       bunzip2 "$file"   ;;
        *.gz)        gunzip  "$file"   ;;
        *.zip)       unzip   "$file"   ;;
        *.7z)        7z x    "$file"   ;;
        *.rar)       unrar x "$file"   ;;
        *.Z)         uncompress "$file" ;;
        *.xz)        xz -d  "$file"   ;;
        *.zst)       zstd -d "$file"  ;;
        *)           echo "'$file' cannot be extracted automatically" ;;
    esac
}

# gitignore — fetch a .gitignore template from gitignore.io
gitignore() {
    if [[ -z "$1" ]]; then
        echo "Usage: gitignore <template[,template2,...]>"
        return 1
    fi
    curl -fsSL "https://www.toptal.com/developers/gitignore/api/$1"
}

# weather — show weather for current location
weather() {
    local city="${1:-}"
    curl -s "https://wttr.in/${city}?format=3"
}

# cheat — cht.sh cheatsheet via ~/bin/cheat or direct URL
cheat() {
    local query="${*// /+}"
    if command -v cheat &>/dev/null; then
        cheat "$@"
    else
        curl -s "https://cht.sh/${query}" | bat --paging=never -l bash 2>/dev/null || curl -s "https://cht.sh/${query}"
    fi
}

# fzf-git-checkout — interactive branch checkout
fgco() {
    local branch
    branch=$(git branch -a | grep -v '\->' | sed 's/^\s*//' | \
        fzf --height 40% --reverse --prompt="Checkout branch: " | \
        sed 's|remotes/origin/||')
    [[ -n "$branch" ]] && git checkout "$branch"
}

# port — check what is listening on a port
port() {
    sudo lsof -i ":$1"
}

# serve — quick http server in current directory
httpserve() {
    local port="${1:-8000}"
    python3 -m http.server "$port"
}

# proj — cd to project
proj() {
    local dir
    dir=$(find ~/projects ~/code ~/ai ~/trading ~/security 2>/dev/null -maxdepth 2 -type d | \
        fzf --height 40% --reverse --prompt="Project: ")
    [[ -n "$dir" ]] && cd "$dir" || return 0
}

# ---------------------------------------------------------------------------
# Local overrides
# ---------------------------------------------------------------------------
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"

# End of ~/.zshrc
ZSHRC_EOF

chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.zshrc"
log_ok "~/.zshrc written."

# ---------------------------------------------------------------------------
# 8. Write ~/.tmux.conf
# ---------------------------------------------------------------------------
log_section "8 · Writing ~/.tmux.conf"

cat > "$TARGET_HOME/.tmux.conf" << 'TMUX_EOF'
# =============================================================================
# ~/.tmux.conf — Tokyo Night tmux configuration
# =============================================================================

# ---------------------------------------------------------------------------
# Prefix: C-a (screen-style)
# ---------------------------------------------------------------------------
unbind C-b
set -g prefix C-a
bind C-a send-prefix

# ---------------------------------------------------------------------------
# General settings
# ---------------------------------------------------------------------------
set -g default-terminal "tmux-256color"
set -ga terminal-overrides ",xterm-256color:Tc"   # true colour
set -g history-limit 50000
set -g display-time 4000
set -g status-interval 5
set -g base-index 1            # windows start at 1
setw -g pane-base-index 1      # panes start at 1
set -g renumber-windows on     # renumber on close
set -g set-titles on
set -g set-titles-string "#h · #S · #W"
set -sg escape-time 0          # no delay for Esc
set -g focus-events on

# ---------------------------------------------------------------------------
# Mouse support
# ---------------------------------------------------------------------------
set -g mouse on

# ---------------------------------------------------------------------------
# Vi keys in copy mode
# ---------------------------------------------------------------------------
set -g mode-keys vi
bind -T copy-mode-vi v   send-keys -X begin-selection
bind -T copy-mode-vi y   send-keys -X copy-pipe-and-cancel "xclip -sel clip 2>/dev/null || xsel --clipboard --input 2>/dev/null || cat"
bind -T copy-mode-vi C-v send-keys -X rectangle-toggle
bind P paste-buffer

# ---------------------------------------------------------------------------
# Window & pane management
# ---------------------------------------------------------------------------
# Split with | and - (intuitive)
bind | split-window -h -c "#{pane_current_path}"
bind - split-window -v -c "#{pane_current_path}"
unbind '"'
unbind '%'

# New window in current path
bind c new-window -c "#{pane_current_path}"

# Smart pane switching (vim-tmux-navigator aware)
bind h select-pane -L
bind j select-pane -D
bind k select-pane -U
bind l select-pane -R

# Resize panes with HJKL
bind -r H resize-pane -L 5
bind -r J resize-pane -D 5
bind -r K resize-pane -U 5
bind -r L resize-pane -R 5

# Fast pane switching without prefix: Alt+arrow
bind -n M-Left  select-pane -L
bind -n M-Right select-pane -R
bind -n M-Up    select-pane -U
bind -n M-Down  select-pane -D

# Quick reload config
bind r source-file ~/.tmux.conf \; display-message "tmux.conf reloaded"

# ---------------------------------------------------------------------------
# Tokyo Night colour palette
# ---------------------------------------------------------------------------
# night: #1a1b26   bg-dark: #16161e   bg: #24283b   fg: #c0caf5
# cyan:  #7dcfff   blue: #7aa2f7      purple: #9d7cd8  green: #9ece6a
# red:   #f7768e   orange: #ff9e64    yellow: #e0af68

TN_BG="#1a1b26"
TN_BG2="#24283b"
TN_FG="#c0caf5"
TN_CYAN="#7dcfff"
TN_BLUE="#7aa2f7"
TN_GREEN="#9ece6a"
TN_RED="#f7768e"
TN_ORANGE="#ff9e64"
TN_YELLOW="#e0af68"
TN_PURPLE="#9d7cd8"
TN_COMMENT="#565f89"

# ---------------------------------------------------------------------------
# Status bar
# ---------------------------------------------------------------------------
set -g status on
set -g status-position bottom
set -g status-justify left

set -g status-style "bg=${TN_BG2},fg=${TN_FG}"
set -g status-left-length 50
set -g status-right-length 100

# Left: session name
set -g status-left "#[bg=${TN_BLUE},fg=${TN_BG},bold] #S #[bg=${TN_BG2},fg=${TN_BLUE}]"

# Right: git branch | battery | date/time
set -g status-right "\
#[fg=${TN_COMMENT}]#{?client_prefix,#[fg=${TN_ORANGE}]PREFIX ,}\
#[fg=${TN_GREEN}] #(cd #{pane_current_path} && git rev-parse --abbrev-ref HEAD 2>/dev/null | head -c 30 || echo '-') \
#[fg=${TN_COMMENT}]│ \
#[fg=${TN_CYAN}]#(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1 | tr -d '\n' | xargs -I{} echo '{}%%' || echo 'AC') \
#[fg=${TN_COMMENT}]│ \
#[fg=${TN_BLUE}] %Y-%m-%d %H:%M"

# Window status
setw -g window-status-style "bg=${TN_BG2},fg=${TN_COMMENT}"
setw -g window-status-format " #I:#W#F "
setw -g window-status-current-style "bg=${TN_BLUE},fg=${TN_BG},bold"
setw -g window-status-current-format " #I:#W#F "
setw -g window-status-activity-style "bg=${TN_BG2},fg=${TN_ORANGE}"

# Pane borders
set -g pane-border-style "fg=${TN_COMMENT}"
set -g pane-active-border-style "fg=${TN_BLUE}"

# Message style
set -g message-style "bg=${TN_ORANGE},fg=${TN_BG},bold"
set -g message-command-style "bg=${TN_BLUE},fg=${TN_BG}"

# Mode highlight
setw -g mode-style "bg=${TN_BLUE},fg=${TN_BG},bold"

# ---------------------------------------------------------------------------
# TPM — Tmux Plugin Manager
# ---------------------------------------------------------------------------
# Install TPM: git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
# Install plugins: prefix + I
set -g @plugin 'tmux-plugins/tpm'
set -g @plugin 'tmux-plugins/tmux-sensible'
set -g @plugin 'tmux-plugins/tmux-yank'
set -g @plugin 'tmux-plugins/tmux-resurrect'
set -g @plugin 'tmux-plugins/tmux-continuum'
set -g @plugin 'christoomey/vim-tmux-navigator'

# Plugin settings
set -g @continuum-restore 'on'
set -g @resurrect-capture-pane-contents 'on'

# Bootstrap TPM automatically if not installed
if "test ! -d ~/.tmux/plugins/tpm" \
   "run 'git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm && ~/.tmux/plugins/tpm/bin/install_plugins'"

# Initialise TMUX plugin manager (keep at bottom of .tmux.conf)
run '~/.tmux/plugins/tpm/tpm'
TMUX_EOF

chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.tmux.conf"
log_ok "~/.tmux.conf written."

# ---------------------------------------------------------------------------
# 9. Create ~/scripts/update-all.sh
# ---------------------------------------------------------------------------
log_section "9 · Creating ~/scripts/update-all.sh"

run_as_user mkdir -p "$TARGET_HOME/scripts"

cat > "$TARGET_HOME/scripts/update-all.sh" << 'UPDATE_EOF'
#!/usr/bin/env bash
# =============================================================================
# ~/scripts/update-all.sh — Update all developer tools
# =============================================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${RESET}  $*"; }
log_ok()      { echo -e "${GREEN}[✔]${RESET}    $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
log_error()   { echo -e "${RED}[✘]${RESET}    $*" >&2; }
log_section() {
    echo -e "\n${BOLD}${CYAN}══════════════════════════════════════${RESET}"
    echo -e "${BOLD}${CYAN}  $*${RESET}"
    echo -e "${BOLD}${CYAN}══════════════════════════════════════${RESET}\n"
}

ERRORS=()

try_update() {
    local name="$1"
    shift
    log_info "Updating $name …"
    if "$@"; then
        log_ok "$name updated."
    else
        log_warn "$name update failed (continuing)."
        ERRORS+=("$name")
    fi
}

# ---------------------------------------------------------------------------
# apt
# ---------------------------------------------------------------------------
log_section "APT System Packages"
try_update "apt packages" bash -c "sudo apt-get update -qq && sudo apt-get upgrade -y -qq && sudo apt-get autoremove -y -qq"

# ---------------------------------------------------------------------------
# Oh My Zsh
# ---------------------------------------------------------------------------
log_section "Oh My Zsh"
if [[ -d "$HOME/.oh-my-zsh" ]]; then
    try_update "oh-my-zsh" bash -c "cd $HOME/.oh-my-zsh && git pull --ff-only"
fi

# Update Powerlevel10k
P10K="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
if [[ -d "$P10K" ]]; then
    try_update "powerlevel10k" bash -c "cd '$P10K' && git pull --ff-only"
fi

# Update Zsh plugins
for plugin_dir in "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"/*/; do
    [[ -d "$plugin_dir/.git" ]] && \
        try_update "zsh-plugin: $(basename $plugin_dir)" bash -c "cd '$plugin_dir' && git pull --ff-only"
done

# ---------------------------------------------------------------------------
# npm global packages
# ---------------------------------------------------------------------------
log_section "npm Global Packages"
if command -v npm &>/dev/null; then
    try_update "npm globals" bash -c "npm update -g 2>/dev/null"
fi

# ---------------------------------------------------------------------------
# pip / pipx / uv
# ---------------------------------------------------------------------------
log_section "Python Tools"
if command -v pip3 &>/dev/null; then
    try_update "pip" bash -c "pip3 install --upgrade pip setuptools wheel 2>/dev/null"
fi
if command -v pipx &>/dev/null; then
    try_update "pipx packages" pipx upgrade-all
fi
if command -v uv &>/dev/null; then
    try_update "uv" bash -c "uv self update 2>/dev/null || pip3 install --upgrade uv"
fi

# ---------------------------------------------------------------------------
# Rust toolchain
# ---------------------------------------------------------------------------
log_section "Rust"
if command -v rustup &>/dev/null; then
    try_update "rustup toolchains" rustup update
fi

# ---------------------------------------------------------------------------
# Go tools
# ---------------------------------------------------------------------------
log_section "Go"
if command -v go &>/dev/null; then
    log_info "Installed Go version: $(go version)"
fi

# ---------------------------------------------------------------------------
# tldr / tealdeer
# ---------------------------------------------------------------------------
log_section "tldr cache"
if command -v tldr &>/dev/null; then
    try_update "tldr cache" tldr --update
fi

# ---------------------------------------------------------------------------
# Starship
# ---------------------------------------------------------------------------
log_section "Starship"
if command -v starship &>/dev/null; then
    try_update "starship" sh -c "$(curl -fsSL https://starship.rs/install.sh) -- --yes"
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo ""
log_section "Update Summary"
if [[ ${#ERRORS[@]} -eq 0 ]]; then
    log_ok "All tools updated successfully!"
else
    log_warn "Completed with ${#ERRORS[@]} warning(s): ${ERRORS[*]}"
fi
echo ""
UPDATE_EOF

chmod +x "$TARGET_HOME/scripts/update-all.sh"
chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/scripts/update-all.sh"
log_ok "~/scripts/update-all.sh created."

# ---------------------------------------------------------------------------
# Completion Summary
# ---------------------------------------------------------------------------
log_section "02-shell-env.sh — Complete"
echo -e "  ${GREEN}✔${RESET}  Zsh installed and set as default shell"
echo -e "  ${GREEN}✔${RESET}  Oh My Zsh installed"
echo -e "  ${GREEN}✔${RESET}  Powerlevel10k theme installed"
echo -e "  ${GREEN}✔${RESET}  Zsh plugins: autosuggestions, syntax-highlighting, history-substring-search, fzf-tab"
echo -e "  ${GREEN}✔${RESET}  Starship prompt installed"
echo -e "  ${GREEN}✔${RESET}  Modern CLI tools: fzf, ripgrep, bat, fd, eza, zoxide, delta, lazygit, tig"
echo -e "  ${GREEN}✔${RESET}  ~/.zshrc written (100k history, all aliases, functions, PATH)"
echo -e "  ${GREEN}✔${RESET}  ~/.tmux.conf written (Tokyo Night theme, mouse, vi keys, TPM)"
echo -e "  ${GREEN}✔${RESET}  ~/scripts/update-all.sh created"
echo ""
log_warn "Reload your shell with: exec zsh  (or log out and back in)"
log_ok "Run next: sudo bash 03-languages.sh"
echo ""
