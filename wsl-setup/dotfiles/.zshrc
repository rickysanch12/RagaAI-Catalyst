# =============================================================================
# Elite Developer .zshrc
# =============================================================================

# Path to Oh My Zsh installation
export ZSH="$HOME/.oh-my-zsh"

# Theme (Powerlevel10k if installed, else robbyrussell)
if [ -d "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k" ]; then
    ZSH_THEME="powerlevel10k/powerlevel10k"
else
    ZSH_THEME="robbyrussell"
fi

# p10k instant prompt
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
    source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Plugins
plugins=(
    git
    docker
    docker-compose
    npm
    node
    python
    rust
    golang
    kubectl
    terraform
    fzf
    zoxide
    tmux
    zsh-autosuggestions
    zsh-syntax-highlighting
    zsh-history-substring-search
    colored-man-pages
    command-not-found
    extract
    z
)

source "$ZSH/oh-my-zsh.sh"

# =============================================================================
# PATH
# =============================================================================
export PATH="$HOME/.local/bin:$PATH"
export PATH="$HOME/bin:$PATH"
export PATH="$HOME/.cargo/bin:$PATH"
export PATH="/usr/local/go/bin:$PATH"
export PATH="$HOME/go/bin:$PATH"
export PATH="$HOME/.bun/bin:$PATH"
export PATH="/opt/node22/bin:$PATH"
export PATH="$HOME/.rbenv/bin:$PATH"
export PATH="$HOME/.pyenv/bin:$PATH"
export PATH="$HOME/.local/bin/launchers:$PATH"
export PATH="$HOME/scripts:$PATH"
export PATH="$HOME/security/tools/bin:$PATH"

# =============================================================================
# ENVIRONMENT
# =============================================================================
export EDITOR=nvim
export VISUAL=nvim
export PAGER=less
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8
export TERM=xterm-256color

# History
export HISTSIZE=100000
export HISTFILESIZE=200000
export HISTTIMEFORMAT="%F %T "
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt SHARE_HISTORY
setopt HIST_VERIFY

# Better completion
setopt AUTO_CD
setopt CORRECT
setopt COMPLETE_ALIASES
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'

# =============================================================================
# TOOL INITS
# =============================================================================
# NVM
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh" --no-use
[ -s "$NVM_DIR/bash_completion" ] && source "$NVM_DIR/bash_completion"

# pyenv
if command -v pyenv &>/dev/null || [ -d "$HOME/.pyenv" ]; then
    export PYENV_ROOT="$HOME/.pyenv"
    eval "$(pyenv init -)"
    eval "$(pyenv virtualenv-init -)" 2>/dev/null || true
fi

# rbenv
command -v rbenv &>/dev/null && eval "$(rbenv init -)"

# zoxide (better cd)
command -v zoxide &>/dev/null && eval "$(zoxide init zsh)"

# fzf
[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git 2>/dev/null || find . -type f'
export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border --preview "bat --style=numbers --color=always {} 2>/dev/null || cat {}"'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git 2>/dev/null || find . -type d'

# Starship (if p10k not used)
# command -v starship &>/dev/null && eval "$(starship init zsh)"

# bun
export BUN_INSTALL="$HOME/.bun"

# Rust/sccache
export RUSTC_WRAPPER=$(command -v sccache 2>/dev/null || echo "")

# Go
export GOPATH="$HOME/go"
export GOROOT="/usr/local/go"

# =============================================================================
# AI KEYS (sourced from separate file for security)
# =============================================================================
[ -f "$HOME/.config/ai-keys.sh" ] && source "$HOME/.config/ai-keys.sh"

# =============================================================================
# ALIASES — NAVIGATION
# =============================================================================
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias ~='cd ~'
alias -- -='cd -'

# Quick project dirs
alias p='cd ~/projects'
alias c='cd ~/code'
alias t='cd ~/trading'
alias s='cd ~/security'
alias ai-dir='cd ~/ai'
alias research='cd ~/ai/research && jupyter lab 2>/dev/null &'

# =============================================================================
# ALIASES — FILE OPERATIONS
# =============================================================================
alias ls='ls --color=auto'
alias ll='ls -alFh --color=auto'
alias la='ls -A --color=auto'
alias lt='ls -alFht --color=auto'
alias lsize='ls -alFS --color=auto'
alias lsd='ls -d */ 2>/dev/null'

# bat as cat
command -v batcat &>/dev/null && alias cat='batcat --style=plain'
command -v bat    &>/dev/null && alias cat='bat --style=plain'
alias catn='command cat'

# eza as ls (if installed)
command -v eza &>/dev/null && {
    alias ls='eza --icons'
    alias ll='eza -alF --icons --git'
    alias lt='eza -alF --icons --git --sort=modified'
    alias tree='eza --tree --icons'
}

# fd as find
command -v fdfind &>/dev/null && alias fd='fdfind'

alias mkdir='mkdir -pv'
alias cp='cp -iv'
alias mv='mv -iv'
alias rm='rm -i'

# =============================================================================
# ALIASES — GIT
# =============================================================================
alias gs='git status -sb'
alias ga='git add'
alias gaa='git add -A'
alias gc='git commit -m'
alias gca='git commit --amend --no-edit'
alias gcae='git commit --amend'
alias gp='git push'
alias gpf='git push --force-with-lease'
alias gpl='git pull --rebase'
alias gl='git log --oneline --graph --decorate -20'
alias glo='git log --oneline -30'
alias gd='git diff'
alias gds='git diff --staged'
alias gco='git checkout'
alias gb='git branch -vv'
alias gba='git branch -a'
alias gbd='git branch -d'
alias gst='git stash'
alias gstp='git stash pop'
alias gstl='git stash list'
alias gt='git tag'
alias grb='git rebase'
alias grbi='git rebase -i'
alias grs='git reset'
alias grsh='git reset --hard'
alias gcl='git clone'
alias gf='git fetch --all --prune'
alias gch='git cherry-pick'
alias lg='lazygit'

# =============================================================================
# ALIASES — AI TOOLS
# =============================================================================
alias ai='claude'
alias ask='claude'
alias cx='codex'
alias aider='aider --model claude-3-5-sonnet-20241022'
alias llm='llm'
alias bb='xdg-open https://www.blackbox.ai/chat 2>/dev/null || echo "https://www.blackbox.ai/chat"'
alias bblab='xdg-open https://www.blackbox.ai/lab 2>/dev/null || echo "https://www.blackbox.ai/lab"'
alias ollama-start='ollama serve &>/dev/null &; echo "Ollama started"'
alias jup='cd ~/ai/notebooks && jupyter lab --no-browser 2>/dev/null &; echo "JupyterLab: http://localhost:8888"'

# =============================================================================
# ALIASES — PYTHON / DEV
# =============================================================================
alias py='python3'
alias pip='pip3'
alias ipy='ipython'
alias venv='python3 -m venv .venv && source .venv/bin/activate && pip install --upgrade pip'
alias activate='source .venv/bin/activate 2>/dev/null || source venv/bin/activate 2>/dev/null'
alias serve='python3 -m http.server 8080'
alias uvx='uv run'

# Node
alias ni='npm install'
alias nr='npm run'
alias ns='npm start'
alias nt='npm test'
alias nb='npm run build'
alias nd='npm run dev'
alias pni='pnpm install'
alias pnr='pnpm run'
alias bi='bun install'
alias br='bun run'

# Docker
alias dk='docker'
alias dkc='docker compose'
alias dkps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
alias dkpsa='docker ps -a'
alias dkim='docker images'
alias dkrm='docker rm'
alias dkrmi='docker rmi'
alias dklog='docker logs -f'
alias dksh='docker exec -it'
alias dkprune='docker system prune -af'
alias dkbuild='docker build -t'

# =============================================================================
# ALIASES — TRADING
# =============================================================================
alias trade='cd ~/trading && [ -f trading-env/bin/activate ] && source trading-env/bin/activate || true'
alias bt='cd ~/trading && python scripts/backtest.sh 2>/dev/null'
alias tdash='streamlit run ~/trading/dashboard/app.py 2>/dev/null &'
alias freqt='cd ~/trading/freqtrade && source .env/bin/activate 2>/dev/null'
alias market='cd ~/trading/research && jupyter lab 2>/dev/null &'

# =============================================================================
# ALIASES — SECURITY
# =============================================================================
alias nse='ls /usr/share/nmap/scripts/ | grep'
alias ports='ss -tlnp'
alias openports='ss -tulpn'
alias listening='lsof -i -P -n | grep LISTEN'
alias myip='curl -s ifconfig.me && echo'
alias localip='hostname -I | awk "{print \$1}"'
alias scanip='nmap -sV -sC -oN ~/security/reports/scan-$(date +%Y%m%d-%H%M%S).txt'
alias sqlm='sqlmap'
alias msf='msfconsole'
alias brup='java -jar ~/tools/burpsuite.jar 2>/dev/null &'

# =============================================================================
# ALIASES — SYSTEM
# =============================================================================
alias update='sudo apt-get update && sudo apt-get upgrade -y && sudo apt-get autoremove -y'
alias install='sudo apt-get install -y'
alias search='apt-cache search'
alias meminfo='free -h && echo && cat /proc/meminfo | grep -E "MemTotal|MemFree|MemAvailable|SwapTotal|SwapFree"'
alias cpuinfo='lscpu | grep -E "Model name|CPU|Thread|Core|Socket"'
alias diskinfo='df -h'
alias psgrep='ps aux | grep -v grep | grep -i'
alias killall='pkill -f'
alias clr='clear'
alias reload='source ~/.zshrc && echo "zshrc reloaded"'
alias zshrc='$EDITOR ~/.zshrc'
alias bashrc='$EDITOR ~/.bashrc'
alias hosts='sudo $EDITOR /etc/hosts'

# WSL-specific
alias wex='explorer.exe . 2>/dev/null'
alias wclip='clip.exe'
alias wpaste='powershell.exe Get-Clipboard 2>/dev/null'
alias wstart='/mnt/c/Windows/System32/cmd.exe /c start'

# =============================================================================
# FUNCTIONS
# =============================================================================

# Make dir and cd into it
mkcd() { mkdir -p "$1" && cd "$1"; }

# Extract any archive
extract() {
    if [ -f "$1" ]; then
        case "$1" in
            *.tar.bz2)  tar xjf "$1"    ;;
            *.tar.gz)   tar xzf "$1"    ;;
            *.tar.xz)   tar xJf "$1"    ;;
            *.bz2)      bunzip2 "$1"    ;;
            *.rar)      unrar e "$1"    ;;
            *.gz)       gunzip "$1"     ;;
            *.tar)      tar xf "$1"     ;;
            *.tbz2)     tar xjf "$1"    ;;
            *.tgz)      tar xzf "$1"    ;;
            *.zip)      unzip "$1"      ;;
            *.Z)        uncompress "$1" ;;
            *.7z)       7z x "$1"       ;;
            *)          echo "'$1' cannot be extracted" ;;
        esac
    else
        echo "'$1' is not a valid file"
    fi
}

# Quick cheatsheet (cht.sh)
cheat() { curl -s "https://cht.sh/$1" | less; }

# Weather
weather() { curl -s "wttr.in/${1:-London}?format=3"; }

# Git: fzf branch checkout
gfco() {
    local branch
    branch=$(git branch -a | fzf --preview 'git log --oneline --decorate {}' | sed 's/remotes\/origin\///' | xargs)
    [ -n "$branch" ] && git checkout "$branch"
}

# Quick HTTP server with port
http() { python3 -m http.server "${1:-8080}"; }

# Search running processes
psg() { ps aux | grep -v grep | grep -i "$1"; }

# Get size of directory
dsize() { du -sh "${1:-.}" | sort -h; }

# Generate .gitignore via API
gitignore() {
    local langs=$(IFS=","; echo "$*")
    curl -sL "https://www.toptal.com/developers/gitignore/api/$langs"
}

# Port scanner shortcut
portscan() { nmap -T4 -F "${1:-localhost}"; }

# Create Python venv and activate
mkvenv() {
    local name="${1:-.venv}"
    python3 -m venv "$name" && source "$name/bin/activate"
    pip install --upgrade pip wheel setuptools
    echo "venv '$name' activated"
}

# Activate trading env
trade-on() {
    source ~/trading/trading-env/bin/activate 2>/dev/null && \
    echo "Trading environment activated" || \
    echo "Trading env not found. Run: bash ~/wsl-setup/modules/07-trading-setup.sh"
}

# Quick AI query
q() { claude "$*"; }

# fzf kill process
fkill() {
    local pid
    pid=$(ps -ef | sed 1d | fzf -m | awk '{print $2}')
    [ -n "$pid" ] && echo "$pid" | xargs kill -9 && echo "Killed: $pid"
}

# JWT decode (no verification)
jwt-decode() {
    echo "$1" | cut -d'.' -f2 | base64 -d 2>/dev/null | python3 -m json.tool
}

# Base64 encode/decode shortcuts
b64e() { echo -n "$1" | base64; }
b64d() { echo -n "$1" | base64 -d; }

# Hex encode/decode
hexe() { echo -n "$1" | xxd -p | tr -d '\n'; echo; }

# URL encode
urle() { python3 -c "import urllib.parse; print(urllib.parse.quote('$1'))"; }

# =============================================================================
# FZF KEYBINDINGS
# =============================================================================
# Ctrl+F: fzf file picker -> opens in editor
bindkey -s '^F' 'nvim $(fzf --preview "bat --color=always {}")\n'

# =============================================================================
# COLORED MAN PAGES
# =============================================================================
export LESS_TERMCAP_mb=$'\e[1;32m'
export LESS_TERMCAP_md=$'\e[1;32m'
export LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_se=$'\e[0m'
export LESS_TERMCAP_so=$'\e[01;33m'
export LESS_TERMCAP_ue=$'\e[0m'
export LESS_TERMCAP_us=$'\e[1;4;31m'

# =============================================================================
# POWERLEVEL10K
# =============================================================================
[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
