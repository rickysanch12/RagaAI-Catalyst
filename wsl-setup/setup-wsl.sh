#!/usr/bin/env bash
# =============================================================================
# WSL Complete Setup Script
# Run this inside WSL (Ubuntu) to get fully configured environment
# Usage: bash setup-wsl.sh [--minimal] [--full]
# =============================================================================

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$HOME/wsl-setup.log"
MINIMAL=${1:-""}

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
log()  { echo -e "${GREEN}[✓]${NC} $*" | tee -a "$LOG_FILE"; }
warn() { echo -e "${YELLOW}[!]${NC} $*" | tee -a "$LOG_FILE"; }
err()  { echo -e "${RED}[✗]${NC} $*" | tee -a "$LOG_FILE"; }
info() { echo -e "${BLUE}[→]${NC} $*" | tee -a "$LOG_FILE"; }

echo "================================================================"
echo "  WSL Complete Setup - $(date)"
echo "  Log: $LOG_FILE"
echo "================================================================"

# ── 1. System update ──────────────────────────────────────────────
info "Updating system packages..."
sudo apt-get update -qq && sudo apt-get upgrade -y -qq
sudo apt-get install -y -qq \
    curl wget git unzip zip tar jq \
    build-essential cmake pkg-config \
    python3 python3-pip python3-venv pipx \
    ca-certificates gnupg lsb-release \
    software-properties-common \
    xdg-utils desktop-file-utils \
    fonts-firacode fonts-noto-color-emoji \
    zsh tmux fzf ripgrep bat fd-find \
    htop btop neofetch \
    wslu  # WSL utilities (xdg-open for Windows)
log "System updated"

# ── 2. Node.js via nvm ────────────────────────────────────────────
if ! command -v node &>/dev/null; then
    info "Installing Node.js (LTS) via nvm..."
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
    export NVM_DIR="$HOME/.nvm"
    source "$NVM_DIR/nvm.sh"
    nvm install --lts
    nvm use --lts
    log "Node.js installed: $(node --version)"
else
    log "Node.js already installed: $(node --version)"
fi

# ── 3. Claude Code ────────────────────────────────────────────────
info "Installing/updating Claude Code..."
npm install -g @anthropic-ai/claude-code 2>/dev/null || \
    npm install -g @anthropic-ai/claude-code --force
log "Claude Code: $(claude --version 2>/dev/null || echo 'installed')"

# ── 4. OpenAI Codex CLI ───────────────────────────────────────────
info "Installing OpenAI Codex CLI..."
npm install -g @openai/codex 2>/dev/null
log "Codex: $(codex --version 2>/dev/null || echo 'installed')"

# ── 5. Blackbox AI ────────────────────────────────────────────────
info "Setting up Blackbox AI..."
# Blackbox CLI (if available via npm)
npm install -g @blackbox-ai/cli 2>/dev/null || warn "Blackbox CLI not on npm - use VS Code extension or web"
# Check if Blackbox desktop app exists on Windows side
BLACKBOX_WIN=$(find /mnt/c/Users/*/AppData/Local/Programs -name "*blackbox*" -type d 2>/dev/null | head -1)
if [ -n "$BLACKBOX_WIN" ]; then
    log "Blackbox desktop app found at: $BLACKBOX_WIN"
else
    warn "Blackbox desktop app not found - download from: https://www.blackbox.ai/download"
fi

# ── 6. GitHub CLI ─────────────────────────────────────────────────
if ! command -v gh &>/dev/null; then
    info "Installing GitHub CLI..."
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | \
        sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] \
        https://cli.github.com/packages stable main" | \
        sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
    sudo apt-get update -qq && sudo apt-get install -y gh
    log "GitHub CLI: $(gh --version | head -1)"
fi

# ── 7. Docker (WSL2) ──────────────────────────────────────────────
if ! command -v docker &>/dev/null; then
    info "Installing Docker..."
    curl -fsSL https://get.docker.com | sudo bash
    sudo usermod -aG docker "$USER"
    log "Docker installed - re-login to use without sudo"
else
    log "Docker: $(docker --version)"
fi

# ── 8. Python tools ───────────────────────────────────────────────
info "Installing Python tools..."
pip3 install --user --quiet uv ruff black isort mypy httpx rich typer 2>/dev/null
pipx install poetry 2>/dev/null || true
log "Python tools installed"

# ── 9. Rust ───────────────────────────────────────────────────────
if ! command -v rustup &>/dev/null; then
    info "Installing Rust..."
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --quiet
    source "$HOME/.cargo/env"
    log "Rust: $(rustc --version)"
else
    log "Rust: $(rustc --version 2>/dev/null)"
fi

# ── 10. Zsh + Oh My Zsh ───────────────────────────────────────────
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    info "Installing Oh My Zsh..."
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
    # Powerlevel10k theme
    git clone --depth=1 https://github.com/romkatv/powerlevel10k.git \
        "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k" 2>/dev/null
    # Plugins
    git clone https://github.com/zsh-users/zsh-autosuggestions \
        "${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions" 2>/dev/null
    git clone https://github.com/zsh-users/zsh-syntax-highlighting \
        "${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting" 2>/dev/null
    log "Oh My Zsh installed"
fi

# ── 11. Desktop shortcuts ─────────────────────────────────────────
info "Creating desktop shortcuts..."
mkdir -p "$HOME/Desktop" "$HOME/.local/share/applications"
LAUNCHERS_DIR="$HOME/.local/bin/launchers"
mkdir -p "$LAUNCHERS_DIR"

# Helper to write a launcher
write_launcher() {
    local name="$1"; local cmd="$2"
    cat > "$LAUNCHERS_DIR/launch-${name}.sh" <<LAUNCHER
#!/usr/bin/env bash
cd "\${WORK_DIR:-\$HOME}"
exec $cmd "\$@"
LAUNCHER
    chmod +x "$LAUNCHERS_DIR/launch-${name}.sh"
}

write_launcher "claude-code" "claude"
write_launcher "codex" "codex"
write_launcher "blackbox" "blackbox"

# Desktop entries
create_desktop() {
    local name="$1"; local display="$2"; local exec="$3"; local comment="$4"; local cats="$5"
    cat > "$HOME/Desktop/${name}.desktop" <<DESKFILE
[Desktop Entry]
Version=1.0
Type=Application
Name=$display
Comment=$comment
Exec=$exec
Icon=$name
Terminal=false
Categories=$cats
Keywords=${name};ai;coding;
StartupNotify=true
DESKFILE
    cp "$HOME/Desktop/${name}.desktop" "$HOME/.local/share/applications/"
    chmod +x "$HOME/Desktop/${name}.desktop"
}

create_desktop "claude-code"   "Claude Code"    "bash -c 'cd \$HOME && claude'" \
    "Anthropic Claude Code CLI" "Development;IDE;ArtificialIntelligence;"
create_desktop "blackbox-ai"   "Blackbox AI"    "$LAUNCHERS_DIR/launch-blackbox.sh" \
    "Blackbox AI coding assistant" "Development;IDE;ArtificialIntelligence;"
create_desktop "blackbox-lab"  "Blackbox Lab"   "xdg-open https://www.blackbox.ai/lab" \
    "Blackbox AI Lab online IDE" "Development;WebApplication;"
create_desktop "openai-codex"  "OpenAI Codex"   "bash -c 'cd \$HOME && codex'" \
    "OpenAI Codex CLI agent" "Development;IDE;ArtificialIntelligence;"
create_desktop "openclaw"      "OpenClaw"       "openclaw" \
    "OpenClaw game engine" "Game;ActionGame;"

log "Desktop shortcuts created"

# ── 12. WSL configuration ─────────────────────────────────────────
info "Configuring WSL..."

# /etc/wsl.conf
if [ ! -f /etc/wsl.conf ]; then
    sudo tee /etc/wsl.conf > /dev/null <<WSL_CONF
[boot]
systemd=true

[network]
hostname=wsl-dev
generateResolvConf=true

[interop]
enabled=true
appendWindowsPath=true

[automount]
enabled=true
mountFsTab=true
root=/mnt/
options=metadata,umask=22,fmask=11

[user]
default=$(whoami)
WSL_CONF
    log "wsl.conf created"
fi

# ~/.wslconfig on Windows side (if accessible)
WIN_HOME=$(wslpath "$(cmd.exe /c echo %USERPROFILE% 2>/dev/null | tr -d '\r')" 2>/dev/null || echo "")
if [ -n "$WIN_HOME" ] && [ -d "$WIN_HOME" ]; then
    cat > "$WIN_HOME/.wslconfig" <<WSLCFG
[wsl2]
memory=8GB
processors=4
swap=2GB
localhostForwarding=true
guiApplications=true
WSLCFG
    log ".wslconfig written to Windows home"
fi

# ── 13. Shell environment (.bashrc / .zshrc) ──────────────────────
info "Configuring shell environment..."

SHELL_ADDITIONS='
# === WSL Dev Environment ===
export EDITOR=nano
export VISUAL=nano
export HISTSIZE=50000
export HISTFILESIZE=100000

# Better ls
alias ls="ls --color=auto"
alias ll="ls -alFh"
alias la="ls -A"
alias l="ls -CF"

# Git shortcuts
alias gs="git status"
alias ga="git add"
alias gc="git commit"
alias gp="git push"
alias gl="git log --oneline --graph --decorate -20"
alias gd="git diff"

# Navigation
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."

# AI Tools
alias ai="claude"
alias ask="claude"
alias cx="codex"
alias bb="blackbox 2>/dev/null || xdg-open https://www.blackbox.ai/chat"

# Dev shortcuts
alias py="python3"
alias pip="pip3"
alias serve="python3 -m http.server 8000"

# fzf integration
[ -f ~/.fzf.bash ] && source ~/.fzf.bash
export FZF_DEFAULT_OPTS="--height 40% --layout=reverse --border"

# bat as cat replacement
command -v batcat &>/dev/null && alias cat="batcat"
command -v bat &>/dev/null && alias cat="bat"

# fd as find replacement
command -v fdfind &>/dev/null && alias fd="fdfind"

# WSL: open Windows Explorer in current dir
alias wex="explorer.exe ."
alias wclip="clip.exe"

# Quick project navigation
[ -d ~/projects ] && alias p="cd ~/projects"
[ -d ~/code ] && alias code="cd ~/code"

# Node/nvm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && source "$NVM_DIR/bash_completion"

# Rust
[ -f "$HOME/.cargo/env" ] && source "$HOME/.cargo/env"
'

for RC in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if [ -f "$RC" ] && ! grep -q "WSL Dev Environment" "$RC"; then
        echo "$SHELL_ADDITIONS" >> "$RC"
        log "Shell additions written to $RC"
    fi
done

# ── 14. Create project directories ────────────────────────────────
info "Creating standard project directories..."
mkdir -p ~/projects ~/code ~/tools ~/scripts ~/downloads
log "Project dirs: ~/projects ~/code ~/tools ~/scripts ~/downloads"

# ── 15. Fix common WSL issues ────────────────────────────────────
info "Fixing common WSL issues..."

# Fix DNS if broken
if ! ping -c1 8.8.8.8 &>/dev/null 2>&1; then
    warn "DNS may be broken - fixing..."
    sudo tee /etc/resolv.conf > /dev/null <<DNS
nameserver 8.8.8.8
nameserver 8.8.4.4
DNS
    log "DNS fixed"
fi

# Fix locale
sudo locale-gen en_US.UTF-8 2>/dev/null
sudo update-locale LANG=en_US.UTF-8 2>/dev/null

# Fix clock skew
command -v hwclock &>/dev/null && sudo hwclock -s 2>/dev/null || true

# Fix Windows interop PATH pollution
if ! grep -q "WSLENV" ~/.bashrc 2>/dev/null; then
    echo 'export WSLENV=PATH/l' >> ~/.bashrc
fi

# ── 16. Install VS Code extensions (if code CLI available) ───────
if command -v code &>/dev/null; then
    info "Installing VS Code extensions..."
    extensions=(
        "GitHub.copilot"
        "blackboxapp.blackbox"
        "ms-python.python"
        "ms-vscode.cpptools"
        "esbenp.prettier-vscode"
        "dbaeumer.vscode-eslint"
        "eamodio.gitlens"
        "ms-azuretools.vscode-docker"
        "redhat.vscode-yaml"
        "streetsidesoftware.code-spell-checker"
    )
    for ext in "${extensions[@]}"; do
        code --install-extension "$ext" --force 2>/dev/null && log "  Extension: $ext"
    done
fi

# ── Done ──────────────────────────────────────────────────────────
echo ""
echo "================================================================"
echo -e "  ${GREEN}WSL Setup Complete!${NC}"
echo "================================================================"
echo ""
echo "  Next steps:"
echo "  1. Restart WSL:  wsl --shutdown  (from PowerShell)"
echo "  2. Set zsh as default:  chsh -s \$(which zsh)"
echo "  3. Set API keys:"
echo "     export ANTHROPIC_API_KEY=your_key"
echo "     export OPENAI_API_KEY=your_key"
echo "  4. Authenticate GitHub CLI:  gh auth login"
echo ""
echo "  Installed tools:"
command -v claude  &>/dev/null && echo "  ✓ Claude Code:  $(claude --version 2>/dev/null)"
command -v codex   &>/dev/null && echo "  ✓ Codex CLI:    $(codex --version 2>/dev/null)"
command -v gh      &>/dev/null && echo "  ✓ GitHub CLI:   $(gh --version | head -1)"
command -v docker  &>/dev/null && echo "  ✓ Docker:       $(docker --version)"
command -v node    &>/dev/null && echo "  ✓ Node.js:      $(node --version)"
command -v python3 &>/dev/null && echo "  ✓ Python:       $(python3 --version)"
command -v rustc   &>/dev/null && echo "  ✓ Rust:         $(rustc --version)"
echo ""
echo "  Log saved to: $LOG_FILE"
