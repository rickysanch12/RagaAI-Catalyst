#!/usr/bin/env bash
# =============================================================================
# ELITE WSL SETUP — Master Orchestrator
# Usage: bash elite-setup.sh [--minimal|--full|--module <name>]
#
# Modules:
#   01-system-base    Base packages, locales, directories
#   02-shell-env      Zsh, Oh My Zsh, tmux, starship, dotfiles
#   03-languages      Node, Python, Rust, Go, Java, Docker
#   04-dev-tools      Neovim, VS Code extensions, Git config, CLI tools
#   05-security       Security research & CTF tools
#   06-ai-agents      AI tools, Ollama, LangChain, research stack
#   07-trading        Trading bots, exchange APIs, backtesting
#   08-optimize       WSL tuning, performance, Windows integration
# =============================================================================

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULES_DIR="$SCRIPT_DIR/modules"
LOG_FILE="$HOME/elite-setup.log"
START_TIME=$(date +%s)

# ── Colors & logging ──────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

log()     { echo -e "${GREEN}✓${NC} $*" | tee -a "$LOG_FILE"; }
warn()    { echo -e "${YELLOW}⚠${NC}  $*" | tee -a "$LOG_FILE"; }
err()     { echo -e "${RED}✗${NC} $*" | tee -a "$LOG_FILE"; }
info()    { echo -e "${BLUE}→${NC} $*" | tee -a "$LOG_FILE"; }
header()  { echo -e "\n${CYAN}${BOLD}══════════════════════════════════════${NC}"; \
            echo -e "${CYAN}${BOLD}  $*${NC}"; \
            echo -e "${CYAN}${BOLD}══════════════════════════════════════${NC}\n"; }

banner() {
    echo -e "${CYAN}${BOLD}"
    cat << 'BANNER'
  ███████╗██╗     ██╗████████╗███████╗    ██╗    ██╗███████╗██╗
  ██╔════╝██║     ██║╚══██╔══╝██╔════╝    ██║    ██║██╔════╝██║
  █████╗  ██║     ██║   ██║   █████╗      ██║ █╗ ██║███████╗██║
  ██╔══╝  ██║     ██║   ██║   ██╔══╝      ██║███╗██║╚════██║██║
  ███████╗███████╗██║   ██║   ███████╗    ╚███╔███╔╝███████║███████╗
  ╚══════╝╚══════╝╚═╝   ╚═╝   ╚══════╝     ╚══╝╚══╝ ╚══════╝╚══════╝
                     ELITE WSL SETUP v2.0
BANNER
    echo -e "${NC}"
    echo -e "  ${BLUE}Log:${NC} $LOG_FILE"
    echo -e "  ${BLUE}Started:${NC} $(date)"
    echo ""
}

# ── Argument parsing ──────────────────────────────────────────────────────────
MODE="full"
SINGLE_MODULE=""
SKIP_MODULES=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --minimal)  MODE="minimal"; shift ;;
        --full)     MODE="full";    shift ;;
        --module)   SINGLE_MODULE="$2"; shift 2 ;;
        --skip)     SKIP_MODULES+=("$2"); shift 2 ;;
        --help|-h)
            echo "Usage: $0 [--minimal|--full|--module <name>|--skip <module>]"
            echo "Modules: 01-system-base 02-shell-env 03-languages 04-dev-tools"
            echo "         05-security 06-ai-agents 07-trading 08-optimize"
            exit 0 ;;
        *) warn "Unknown arg: $1"; shift ;;
    esac
done

# ── Prerequisites ─────────────────────────────────────────────────────────────
check_prereqs() {
    if [[ "$EUID" -eq 0 ]]; then
        warn "Running as root — some user-specific tools may install system-wide"
    fi
    # Use curl instead of ping (ICMP may be blocked in containers/some WSL configs)
    if ! curl -fsSL --connect-timeout 5 https://debian.org &>/dev/null && \
       ! curl -fsSL --connect-timeout 5 https://google.com &>/dev/null; then
        err "No internet connection. Fix DNS: sudo sh -c 'echo nameserver 8.8.8.8 > /etc/resolv.conf'"
        exit 1
    fi
    log "Prerequisites OK"
}

# ── Run a module ──────────────────────────────────────────────────────────────
run_module() {
    local module_file="$1"
    local module_name
    module_name=$(basename "$module_file" .sh)

    # Check if skipped
    for skip in "${SKIP_MODULES[@]:-}"; do
        if [[ "$module_name" == *"$skip"* ]]; then
            warn "Skipping: $module_name"
            return
        fi
    done

    if [[ ! -f "$module_file" ]]; then
        warn "Module not found: $module_file"
        return
    fi

    header "$module_name"
    if bash "$module_file" 2>&1 | tee -a "$LOG_FILE"; then
        log "Module complete: $module_name"
    else
        err "Module failed: $module_name (continuing...)"
    fi
}

# ── Install dotfiles ──────────────────────────────────────────────────────────
install_dotfiles() {
    header "Installing Dotfiles"
    DOTFILES_DIR="$SCRIPT_DIR/dotfiles"

    # Backup existing files
    for f in .zshrc .tmux.conf .gitconfig .p10k.zsh; do
        if [ -f "$HOME/$f" ] && [ ! -f "$HOME/${f}.bak" ]; then
            cp "$HOME/$f" "$HOME/${f}.bak"
            info "Backed up: ~/$f → ~/${f}.bak"
        fi
    done

    # Copy dotfiles
    [ -f "$DOTFILES_DIR/.zshrc"    ] && cp "$DOTFILES_DIR/.zshrc"    "$HOME/" && log "~/.zshrc installed"
    [ -f "$DOTFILES_DIR/.tmux.conf"] && cp "$DOTFILES_DIR/.tmux.conf" "$HOME/" && log "~/.tmux.conf installed"
    [ -f "$DOTFILES_DIR/.gitconfig"] && cp "$DOTFILES_DIR/.gitconfig" "$HOME/" && log "~/.gitconfig installed"

    # Neovim config
    if [ -d "$DOTFILES_DIR/nvim" ]; then
        mkdir -p "$HOME/.config/nvim"
        cp -r "$DOTFILES_DIR/nvim/"* "$HOME/.config/nvim/"
        log "~/.config/nvim/ installed"
    fi

    # Starship config
    if [ -f "$DOTFILES_DIR/starship.toml" ]; then
        mkdir -p "$HOME/.config"
        cp "$DOTFILES_DIR/starship.toml" "$HOME/.config/"
        log "~/.config/starship.toml installed"
    fi

    # AI keys template
    if [ -f "$SCRIPT_DIR/configs/ai-keys.sh" ]; then
        mkdir -p "$HOME/.config"
        if [ ! -f "$HOME/.config/ai-keys.sh" ]; then
            cp "$SCRIPT_DIR/configs/ai-keys.sh" "$HOME/.config/"
            chmod 600 "$HOME/.config/ai-keys.sh"
            log "~/.config/ai-keys.sh installed (fill in your API keys!)"
        else
            warn "~/.config/ai-keys.sh already exists — not overwriting"
        fi
    fi
}

# ── Setup project dirs ────────────────────────────────────────────────────────
setup_dirs() {
    header "Creating Project Directory Structure"
    dirs=(
        ~/projects ~/code ~/tools ~/scripts
        ~/research ~/trading ~/security ~/ai
        ~/ai/notebooks ~/ai/models ~/ai/research ~/ai/frameworks
        ~/trading/freqtrade ~/trading/research ~/trading/strategies
        ~/trading/data ~/trading/scripts ~/trading/backtest-results
        ~/security/wordlists ~/security/tools ~/security/ctf
        ~/security/reports ~/security/scripts
        ~/.config ~/.local/bin ~/.local/share/applications
        ~/Desktop
    )
    for d in "${dirs[@]}"; do
        mkdir -p "$d"
    done
    log "Directory structure created"

    # Copy agent scripts
    cp "$SCRIPT_DIR/ai-agents/research-agent.py" ~/ai/ 2>/dev/null && log "research-agent.py → ~/ai/"
    cp "$SCRIPT_DIR/ai-agents/coding-agent.py"   ~/ai/ 2>/dev/null && log "coding-agent.py → ~/ai/"

    # Copy trading files
    mkdir -p ~/trading/dashboard ~/trading/scripts
    cp "$SCRIPT_DIR/trading/dashboard.py"               ~/trading/dashboard/ 2>/dev/null
    cp "$SCRIPT_DIR/trading/requirements-trading.txt"   ~/trading/ 2>/dev/null
    cp "$SCRIPT_DIR/configs/docker-compose.trading.yml" ~/trading/ 2>/dev/null
    cp "$SCRIPT_DIR/configs/docker-compose.ai.yml"      ~/ai/ 2>/dev/null
    log "Trading and AI files copied to home dirs"
}

# ── Final summary ─────────────────────────────────────────────────────────────
final_summary() {
    local end_time=$(date +%s)
    local elapsed=$(( end_time - START_TIME ))

    header "SETUP COMPLETE"
    echo -e "${GREEN}${BOLD}  Setup finished in ${elapsed}s${NC}\n"
    echo -e "${BOLD}  Installed Tools:${NC}"

    check_tool() { command -v "$1" &>/dev/null && echo -e "  ${GREEN}✓${NC} $1 $(${2:-$1 --version 2>/dev/null | head -1})" || echo -e "  ${RED}✗${NC} $1"; }

    check_tool "claude"   "claude --version"
    check_tool "codex"    "codex --version"
    check_tool "node"     "node --version"
    check_tool "python3"  "python3 --version"
    check_tool "rustc"    "rustc --version"
    check_tool "go"       "go version"
    check_tool "docker"   "docker --version"
    check_tool "gh"       "gh --version"
    check_tool "nvim"     "nvim --version"
    check_tool "zsh"      "zsh --version"
    check_tool "tmux"     "tmux -V"
    check_tool "fzf"      "fzf --version"
    check_tool "rg"       "rg --version"
    check_tool "nmap"     "nmap --version"
    check_tool "ollama"   "ollama --version"
    check_tool "aider"    "aider --version"

    echo ""
    echo -e "${BOLD}  Next Steps:${NC}"
    echo -e "  ${CYAN}1.${NC} Restart WSL:          wsl --shutdown  (PowerShell)"
    echo -e "  ${CYAN}2.${NC} Set default shell:     chsh -s \$(which zsh)"
    echo -e "  ${CYAN}3.${NC} Fill in API keys:      nano ~/.config/ai-keys.sh"
    echo -e "  ${CYAN}4.${NC} Set git identity:      git config --global user.name 'Name'"
    echo -e "                          git config --global user.email 'email'"
    echo -e "  ${CYAN}5.${NC} Auth GitHub CLI:        gh auth login"
    echo -e "  ${CYAN}6.${NC} Install tmux plugins:  tmux + <prefix>I"
    echo -e "  ${CYAN}7.${NC} Start AI stack:         docker compose -f ~/ai/docker-compose.ai.yml up -d"
    echo -e "  ${CYAN}8.${NC} Start trading stack:    docker compose -f ~/trading/docker-compose.trading.yml up -d"
    echo -e "  ${CYAN}9.${NC} Launch dashboard:       streamlit run ~/trading/dashboard.py"
    echo -e "  ${CYAN}10.${NC} Research agent:         python ~/ai/research-agent.py 'your question'"
    echo ""
    echo -e "  ${BLUE}Log:${NC} $LOG_FILE"
}

# ── MAIN ─────────────────────────────────────────────────────────────────────
main() {
    banner
    check_prereqs

    if [ -n "$SINGLE_MODULE" ]; then
        run_module "$MODULES_DIR/${SINGLE_MODULE}.sh"
    else
        case "$MODE" in
            minimal)
                run_module "$MODULES_DIR/01-system-base.sh"
                run_module "$MODULES_DIR/02-shell-env.sh"
                run_module "$MODULES_DIR/03-languages.sh"
                run_module "$MODULES_DIR/04-dev-tools.sh"
                ;;
            full|*)
                run_module "$MODULES_DIR/01-system-base.sh"
                run_module "$MODULES_DIR/02-shell-env.sh"
                run_module "$MODULES_DIR/03-languages.sh"
                run_module "$MODULES_DIR/04-dev-tools.sh"
                run_module "$MODULES_DIR/05-security-tools.sh"
                run_module "$MODULES_DIR/06-ai-agents.sh"
                run_module "$MODULES_DIR/07-trading-setup.sh"
                run_module "$MODULES_DIR/08-optimize-wsl.sh"
                ;;
        esac
    fi

    install_dotfiles
    setup_dirs
    final_summary
}

main "$@"
