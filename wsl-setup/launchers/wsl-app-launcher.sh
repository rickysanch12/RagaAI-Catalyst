#!/usr/bin/env bash
# =============================================================================
# WSL Elite App Launcher
# A beautiful fzf-based app menu — runs in any terminal
# Usage: wsl-launcher   (or bind to a hotkey)
# =============================================================================

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

# ── Terminal detection ────────────────────────────────────────────────────────
detect_terminal() {
    for t in wezterm kitty alacritty gnome-terminal konsole xfce4-terminal xterm; do
        command -v "$t" &>/dev/null && echo "$t" && return
    done
    echo "none"
}

open_in_term() {
    local title="$1"; shift
    local cmd="$*"
    local term
    term=$(detect_terminal)
    case "$term" in
        wezterm)      wezterm start --title "$title" -- bash -c "$cmd; exec bash" ;;
        kitty)        kitty --title "$title" bash -c "$cmd; exec bash" ;;
        alacritty)    alacritty --title "$title" -e bash -c "$cmd; exec bash" ;;
        gnome-terminal) gnome-terminal --title "$title" -- bash -c "$cmd; exec bash" ;;
        konsole)      konsole --title "$title" -e bash -c "$cmd; exec bash" ;;
        xfce4-terminal) xfce4-terminal --title "$title" -e "bash -c '$cmd; exec bash'" ;;
        xterm)        xterm -title "$title" -e bash -c "$cmd; exec bash" ;;
        none)         # WSL: open in Windows Terminal
            if [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
                /mnt/c/Windows/System32/cmd.exe /c "start wt.exe wsl -e bash -c \"$cmd; exec bash\"" 2>/dev/null
            else
                bash -c "$cmd"
            fi ;;
    esac
}

open_browser() {
    local url="$1"
    for b in xdg-open google-chrome chromium-browser firefox; do
        command -v "$b" &>/dev/null && "$b" "$url" & return
    done
    [ -f /proc/sys/fs/binfmt_misc/WSLInterop ] && \
        /mnt/c/Windows/System32/cmd.exe /c "start $url" 2>/dev/null
}

# ── App registry ─────────────────────────────────────────────────────────────
# Format: "ICON  CATEGORY  NAME|description|action_type|command_or_url"
declare -a APPS=(
    # ── AI TOOLS ─────────────────────────────────────────────────────────────
    "🤖  AI          Claude Code|Anthropic Claude Code CLI|term|claude"
    "🧠  AI          OpenAI Codex|OpenAI Codex CLI agent|term|codex"
    "🔧  AI          Aider|AI pair programming in terminal|term_env|trading:aider"
    "🔬  AI          Research Agent|Claude research agent (web+arXiv+code)|term_env|ai:python ~/ai/research-agent.py"
    "💻  AI          Coding Agent|Claude coding agent (read/write/run)|term_env|ai:python ~/ai/coding-agent.py"
    "🦙  AI          Ollama|Local LLM server (Llama3/Mistral/CodeLlama)|term|ollama run llama3"
    "🌐  AI          Ollama Web UI|Browser chat UI for local LLMs|browser|http://localhost:3001"
    "⚡  AI          LiteLLM Proxy|Unified API for all LLMs|browser|http://localhost:4000"
    "📓  AI          Jupyter AI Lab|AI research notebooks (port 8889)|term_jupyter_ai|"
    "🟦  AI          Blackbox AI|Blackbox AI coding assistant|browser|https://www.blackbox.ai/chat"
    "🧪  AI          Blackbox Lab|Blackbox AI online IDE|browser|https://www.blackbox.ai/lab"

    # ── TRADING ──────────────────────────────────────────────────────────────
    "📈  Trading     Dashboard|Streamlit trading dashboard|term_env|trading:streamlit run ~/trading/dashboard/dashboard.py"
    "🤖  Trading     Freqtrade Bot|Start Freqtrade in dry-run mode|term_env|freqtrade:bash ~/trading/freqtrade/start-dry-run.sh"
    "📊  Trading     Jupyter Trading|Trading research notebooks (port 8888)|term_jupyter_trading|"
    "📉  Trading     Backtest|Run backtesting suite|term_env|trading:bash ~/trading/scripts/backtest.sh"
    "🔢  Trading     Fetch Data|Download OHLCV data|term_env|trading:python ~/trading/scripts/fetch-data.py"
    "🗄️  Trading     Grafana|Market data dashboards|browser|http://localhost:3000"
    "🐘  Trading     PostgreSQL Shell|Connect to trading database|term|PGPASSWORD=tradingpass123 psql -h localhost -U trader trading"
    "🔴  Trading     Redis CLI|Redis cache shell|term|redis-cli"

    # ── DEVELOPMENT ──────────────────────────────────────────────────────────
    "📝  Dev         Neovim|Neovim IDE (opens ~)|term|nvim ~"
    "🦥  Dev         Lazygit|Terminal Git UI|term|lazygit"
    "📦  Dev         Docker Desktop|Docker container manager|term|docker ps"
    "🐙  Dev         GitHub CLI|GitHub from terminal|term|gh repo list"
    "🔵  Dev         VS Code|Visual Studio Code|cmd|code ."
    "📟  Dev         tmux Session|New tmux session|term|tmux new-session -A -s main"
    "🌐  Dev         HTTP Server|Python HTTP server on :8080|term|cd ~ && python3 -m http.server 8080"

    # ── SECURITY ─────────────────────────────────────────────────────────────
    "🔍  Security    Nmap Scan|Interactive nmap network scanner|term_security|"
    "💉  Security    SQLmap|SQL injection tester|term|sqlmap --wizard"
    "🦠  Security    Metasploit|Metasploit Framework console|term|msfconsole"
    "🔑  Security    Hashcat|GPU password cracker|term|hashcat --help"
    "🎯  Security    Nuclei|Vulnerability scanner|term|nuclei -h"
    "🕵️  Security    theHarvester|OSINT recon tool|term_security_recon|"
    "🧬  Security    Radare2|Reverse engineering framework|term|r2 -h"
    "🔐  Security    CTF Workspace|Open ~/security/ctf/ in nvim|term|nvim ~/security/ctf/"

    # ── SYSTEM ───────────────────────────────────────────────────────────────
    "📊  System      btop|System resource monitor|term|btop"
    "🐳  System      Docker Compose AI|Start AI stack (Ollama+ChromaDB+etc)|term|docker compose -f ~/ai/docker-compose.ai.yml up -d && echo Done"
    "📈  System      Docker Compose Trading|Start trading stack|term|docker compose -f ~/trading/docker-compose.trading.yml up -d && echo Done"
    "🔄  System      Update All|Update system + tools|term|bash ~/scripts/update-all.sh"
    "⚙️  System      WSL Config|Edit wsl.conf and settings|term|sudo nvim /etc/wsl.conf"
    "🔑  System      Edit API Keys|Set AI and trading API keys|term|nvim ~/.config/ai-keys.sh"
    "📂  System      File Manager|Browse filesystem with lf/ranger|term|command -v lf &>/dev/null && lf || ranger 2>/dev/null || nvim -c 'Neotree'"
)

# ── Activate environment helper ───────────────────────────────────────────────
get_activate_cmd() {
    local env_name="$1"
    case "$env_name" in
        ai)       echo "[ -d ~/ai/research-env ] && source ~/ai/research-env/bin/activate 2>/dev/null; [ -f ~/.config/ai-keys.sh ] && source ~/.config/ai-keys.sh" ;;
        trading)  echo "[ -d ~/trading/trading-env ] && source ~/trading/trading-env/bin/activate 2>/dev/null || true; [ -f ~/trading/.env ] && export \$(grep -v '^#' ~/trading/.env | xargs) 2>/dev/null; cd ~/trading" ;;
        freqtrade) echo "[ -d ~/trading/freqtrade/.env ] && source ~/trading/freqtrade/.env/bin/activate 2>/dev/null; cd ~/trading/freqtrade" ;;
        security) echo "cd ~/security; [ -f ~/.config/ai-keys.sh ] && source ~/.config/ai-keys.sh" ;;
        *)        echo "[ -f ~/.config/ai-keys.sh ] && source ~/.config/ai-keys.sh" ;;
    esac
}

launch_app() {
    local name="$1"
    local desc="$2"
    local action="$3"
    local cmd="$4"

    case "$action" in
        term)
            open_in_term "$name" "source ~/.zshrc 2>/dev/null || source ~/.bashrc 2>/dev/null; [ -f ~/.config/ai-keys.sh ] && source ~/.config/ai-keys.sh; $cmd"
            ;;
        term_env)
            local env="${cmd%%:*}"
            local real_cmd="${cmd#*:}"
            local activate
            activate=$(get_activate_cmd "$env")
            open_in_term "$name" "source ~/.zshrc 2>/dev/null || source ~/.bashrc 2>/dev/null; $activate; $real_cmd"
            ;;
        browser)
            open_browser "$cmd"
            ;;
        cmd)
            eval "$cmd" &
            ;;
        term_jupyter_ai)
            local activate
            activate=$(get_activate_cmd "ai")
            open_in_term "Jupyter AI Lab" "source ~/.zshrc 2>/dev/null; $activate; echo 'Starting JupyterLab on http://localhost:8889'; jupyter lab --no-browser --port=8889 --ip=0.0.0.0 --notebook-dir=~/ai/notebooks 2>&1"
            sleep 2 && open_browser "http://localhost:8889" &
            ;;
        term_jupyter_trading)
            local activate
            activate=$(get_activate_cmd "trading")
            open_in_term "Jupyter Trading" "source ~/.zshrc 2>/dev/null; $activate; echo 'Starting JupyterLab on http://localhost:8888'; jupyter lab --no-browser --port=8888 --ip=0.0.0.0 --notebook-dir=~/trading/research 2>&1"
            sleep 2 && open_browser "http://localhost:8888" &
            ;;
        term_security)
            open_in_term "Nmap Scanner" "source ~/.zshrc 2>/dev/null; cd ~/security; echo ''; echo 'Quick Scan:  nmap -sV -sC -T4 <target>'; echo 'Full Scan:   nmap -sV -sC -p- -T4 <target>'; echo 'Script Scan: nmap --script=vuln <target>'; echo ''; read -rp 'Enter target: ' TARGET; nmap -sV -sC -T4 \$TARGET | tee ~/security/reports/scan-\$(date +%Y%m%d-%H%M)-\$TARGET.txt"
            ;;
        term_security_recon)
            open_in_term "theHarvester OSINT" "source ~/.zshrc 2>/dev/null; cd ~/security; echo ''; read -rp 'Enter domain to recon: ' DOMAIN; theHarvester -d \$DOMAIN -b all 2>/dev/null || python3 -m theHarvester -d \$DOMAIN -b all; exec bash"
            ;;
    esac
}

# ── Main fzf menu ─────────────────────────────────────────────────────────────
main() {
    if ! command -v fzf &>/dev/null; then
        echo -e "${YELLOW}fzf not found — installing...${NC}"
        sudo apt-get install -y fzf 2>/dev/null || \
            git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf && ~/.fzf/install --all
    fi

    local header
    header="$(echo -e "${CYAN}${BOLD}  WSL Elite Launcher${NC}  |  ${YELLOW}Enter${NC}=open  ${YELLOW}Ctrl+C${NC}=exit  |  Type to filter")"

    # Build display list
    local display_list=()
    for app in "${APPS[@]}"; do
        local name
        local desc
        name=$(echo "$app" | cut -d'|' -f1)
        desc=$(echo "$app" | cut -d'|' -f2)
        display_list+=("$(printf "%-42s  %s" "$name" "$desc")")
    done

    local selected
    selected=$(printf '%s\n' "${display_list[@]}" | \
        fzf \
            --ansi \
            --prompt "  Launch: " \
            --header "  🚀 WSL Elite Launcher  |  Enter=open  Ctrl+C=exit" \
            --height=80% \
            --layout=reverse \
            --border=rounded \
            --info=inline \
            --no-sort \
            --color='bg:#1a1b26,bg+:#24283b,fg:#a9b1d6,fg+:#c0caf5,hl:#7aa2f7,hl+:#7dcfff,prompt:#7aa2f7,pointer:#f7768e,marker:#9ece6a,header:#565f89,border:#3b4261' \
            --preview-window=hidden \
    )

    [ -z "$selected" ] && exit 0

    # Find matching app entry
    local selected_name
    selected_name=$(echo "$selected" | awk '{print $1, $2, $3}' | sed 's/[[:space:]]*$//')

    for app in "${APPS[@]}"; do
        local app_display
        app_display=$(echo "$app" | cut -d'|' -f1)
        if [[ "$selected" == *"$(echo "$app_display" | sed 's/[^|]*//' | xargs)"* ]] || \
           [[ "$selected" == *"$(echo "$app_display" | awk '{print $NF}')"* ]]; then
            local name desc action cmd
            name=$(echo "$app" | cut -d'|' -f1 | sed 's/.*  //' | sed 's/  .*//')
            desc=$(echo "$app" | cut -d'|' -f2)
            action=$(echo "$app" | cut -d'|' -f3)
            cmd=$(echo "$app" | cut -d'|' -f4)
            launch_app "$name" "$desc" "$action" "$cmd"
            return
        fi
    done
}

main "$@"
