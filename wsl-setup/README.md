# 🚀 Elite WSL Developer Environment

A fully automated, batteries-included WSL2 setup for AI engineering, algorithmic trading, security research, and general development. One script installs and wires together a complete professional environment.

---

## 📋 Table of Contents

- [Quick Start](#-quick-start)
- [What Gets Installed](#-what-gets-installed)
- [Modules](#-modules)
- [Dotfiles](#-dotfiles)
- [AI Agents](#-ai-agents)
- [Trading Stack](#-trading-stack)
- [Configs & Docker Compose](#-configs--docker-compose)
- [Directory Structure](#-directory-structure)
- [Key Aliases](#-key-aliases)
- [Post-Install Checklist](#-post-install-checklist)

---

## ⚡ Quick Start

```bash
# Clone and enter the setup directory
cd ~/
git clone <repo> && cd RagaAI-Catalyst/wsl-setup

# Full elite setup — installs all 8 modules
bash elite-setup.sh

# Minimal setup — skips security, trading, and AI modules
bash elite-setup.sh --minimal

# Install a single module
bash elite-setup.sh --module 06-ai-agents

# Skip a specific module
bash elite-setup.sh --skip 07-trading
```

> **Tip:** Run as your normal user (not root). The script will `sudo` when needed.

---

## 🗺️ What Gets Installed

| Category | Tools |
|---|---|
| **Shell** | Zsh, Oh My Zsh, Powerlevel10k, Starship, tmux |
| **Languages** | Node (nvm), Python (pyenv), Rust, Go, Java 21, Ruby |
| **DevOps** | Docker, GitHub CLI, kubectl, Helm, Terraform |
| **Dev Tools** | Neovim + lazy.nvim, Git delta, lazygit, eza, zoxide, bat, fzf |
| **AI Agents** | Claude Code, Codex CLI, Aider, Ollama, LangChain, CrewAI, AutoGen |
| **Trading** | ccxt, backtrader, vectorbt, freqtrade, pandas-ta, Streamlit |
| **Security** | nmap, sqlmap, nikto, metasploit, hashcat, nuclei, radare2 |
| **Databases** | PostgreSQL, Redis, InfluxDB, ChromaDB |

---

## 🧩 Modules

Modules live in `wsl-setup/modules/` and run in order. Each is idempotent — safe to re-run.

### 01 — System Base (`01-system-base.sh`)
- Updates APT and installs core Ubuntu packages (build-essential, curl, git, unzip, etc.)
- Configures locales (`en_US.UTF-8`)
- Creates the standard project directory tree under `~/`

### 02 — Shell Environment (`02-shell-env.sh`)
- Installs **Zsh** and sets it as the default shell
- Installs **Oh My Zsh** with plugins: `zsh-autosuggestions`, `zsh-syntax-highlighting`, `zsh-completions`, `fzf-tab`
- Applies **Powerlevel10k** theme and **Starship** prompt
- Installs and configures **tmux** with TPM (Tmux Plugin Manager)
- Deploys all dotfiles from `wsl-setup/dotfiles/`

### 03 — Languages (`03-languages.sh`)
- **Node.js** — latest LTS via `nvm`
- **Python** — latest stable via `pyenv` + `pipx`, `uv`, `ruff`, `black`
- **Rust** — via `rustup` with stable toolchain
- **Go** — latest stable binary install
- **Java 21** — OpenJDK via `sdk` (SDKMAN)
- **Ruby** — via `rbenv`
- **Docker** — Docker Engine + Docker Compose plugin, rootless config
- **GitHub CLI** — `gh` with `gh copilot` extension
- **kubectl + Helm** — latest stable releases
- **Terraform** — latest via HashiCorp APT repo

### 04 — Dev Tools (`04-dev-tools.sh`)
- **Neovim** — AppImage or latest release + `lazy.nvim` plugin manager + full IDE config
- **VS Code extensions** — installed via `code --install-extension` for WSL use
- **Git** — configured with `delta` as pager, useful global aliases
- **lazygit** — terminal Git UI
- **eza** — modern `ls` replacement with icons
- **zoxide** — smarter `cd` with frecency ranking
- **bat** — `cat` with syntax highlighting
- **fd** — fast `find` alternative
- **fzf** — fuzzy finder with shell key bindings
- **cht.sh** — cheatsheet CLI
- **tldr** — simplified man pages
- **httpie** — user-friendly HTTP client
- **pre-commit** — Git hook framework

### 05 — Security Tools (`05-security-tools.sh`)

> ⚠️ For authorized security research, CTF challenges, and penetration testing only.

| Tool | Use |
|---|---|
| `nmap` | Network scanning & enumeration |
| `sqlmap` | SQL injection testing |
| `nikto` | Web server vulnerability scanner |
| `gobuster` / `ffuf` | Directory & DNS fuzzing |
| `nuclei` | Template-based vulnerability scanning |
| `metasploit` | Exploitation framework |
| `hashcat` / `john` | Password cracking |
| `hydra` | Network login brute-forcing |
| `pwntools` | CTF exploit development library |
| `theHarvester` | OSINT / email harvesting |
| `subfinder` | Subdomain enumeration |
| `binwalk` | Firmware analysis |
| `volatility3` | Memory forensics |
| `radare2` | Reverse engineering framework |

### 06 — AI Agents (`06-ai-agents.sh`)
- **Claude Code** — Anthropic's official CLI (`claude`)
- **Codex CLI** — OpenAI Codex terminal agent (`codex`)
- **Aider** — AI pair programming in the terminal
- **Ollama** — Local LLM runtime + **Open WebUI** (Docker)
- **LangChain** — LLM application framework
- **CrewAI** — Multi-agent orchestration
- **AutoGen** — Microsoft multi-agent conversations
- **pydantic-ai** — Type-safe AI applications
- **ChromaDB** — Local vector database
- **JupyterLab** — Notebook environment
- Copies `research-agent.py`, `coding-agent.py` to `~/ai/`
- Copies `docker-compose.ai.yml` to `~/ai/`

### 07 — Trading Setup (`07-trading-setup.sh`)
- **ccxt** — Cryptocurrency exchange library (300+ exchanges)
- **backtrader** — Python backtesting framework
- **vectorbt** — High-performance vectorized backtesting
- **freqtrade** — Crypto trading bot with strategy editor
- **pandas-ta** — Technical analysis indicators
- **scikit-learn** — ML for signal generation
- **Streamlit** — Live trading dashboard
- **PostgreSQL** — Trade history & strategy storage
- **Redis** — Caching and pub/sub
- **InfluxDB** — Time-series market data
- Sets up `~/trading/` with strategies, data, and scripts directories

### 08 — Optimize WSL (`08-optimize-wsl.sh`)
- Writes `/etc/wsl.conf` — systemd enabled, hostname, automount options
- Generates `.wslconfig` template for Windows home (memory, CPU, swap limits)
- Applies `sysctl` tuning for network performance and inotify limits
- Adds Windows integration helpers: `pbcopy`, `pbpaste`, `wsl-open`
- Fixes DNS resolution (`/etc/resolv.conf` management)
- Enables and starts `systemd` user services

---

## 📁 Dotfiles

Stored in `wsl-setup/dotfiles/` — deployed automatically by module 02.

| File | Description |
|---|---|
| `.zshrc` | Full Zsh config: aliases, functions, tool initializations, PATH management |
| `.tmux.conf` | Tokyo Night theme, mouse support, vi-keys, TPM plugin list |
| `.gitconfig` | `delta` as pager, `difftool`, shorthand aliases (`lg`, `undo`, `aliases`) |
| `nvim/init.lua` | Full Neovim IDE — LSP, Treesitter, Telescope, nvim-cmp, Tokyo Night |
| `starship.toml` | Tokyo Night prompt: git status, language versions, execution time |

---

## 🤖 AI Agents

Located in `wsl-setup/ai-agents/` — deployed to `~/ai/` by module 06.

### `research-agent.py`
Claude-powered research agent with tool use:
- **Web search** via Brave/Serper API
- **arXiv paper search** for academic research
- **Code execution** in a sandboxed subprocess
- Maintains conversation context across turns

```bash
python ~/ai/research-agent.py "What are the latest advances in mixture-of-experts?"
```

### `coding-agent.py`
Claude coding agent with filesystem access:
- **Read/write files** in your project directories
- **Run tests** and capture output
- **Iterate** on code based on test results
- Configured for the Python and JS stacks in this environment

```bash
python ~/ai/coding-agent.py "Add type hints to all functions in ./src/"
```

### `requirements-ai.txt`
Full AI Python stack pinned for compatibility:
`anthropic`, `openai`, `langchain`, `crewai`, `autogen`, `pydantic-ai`, `chromadb`, `sentence-transformers`, `jupyterlab`, and more.

---

## 📈 Trading Stack

Located in `wsl-setup/trading/` — deployed to `~/trading/` by module 07.

### `dashboard.py`
Streamlit trading dashboard featuring:
- Live portfolio positions and P&L
- Interactive price charts (Plotly)
- Backtest results visualization
- Strategy performance metrics

```bash
tdash   # alias → streamlit run ~/trading/dashboard/dashboard.py
```

### `requirements-trading.txt`
Full trading Python stack:
`ccxt`, `backtrader`, `vectorbt`, `freqtrade`, `pandas-ta`, `ta-lib`, `scikit-learn`, `streamlit`, `plotly`, `sqlalchemy`, `redis`, and more.

---

## 🐳 Configs & Docker Compose

All configs live in `wsl-setup/configs/` — deployed by modules 06 and 07.

### `ai-keys.sh`
API key template — fill this in after install:

```bash
nano ~/.config/ai-keys.sh
```

| Variable | Service |
|---|---|
| `ANTHROPIC_API_KEY` | Claude API |
| `OPENAI_API_KEY` | OpenAI / Codex |
| `GROQ_API_KEY` | Groq fast inference |
| `BINANCE_API_KEY` / `BINANCE_SECRET` | Binance trading |
| `ALPACA_API_KEY` / `ALPACA_SECRET` | Alpaca stock trading |

### `docker-compose.ai.yml`
AI infrastructure stack:

```bash
docker compose -f ~/ai/docker-compose.ai.yml up -d
```

| Service | Port | Description |
|---|---|---|
| **Ollama** | 11434 | Local LLM runtime |
| **Open WebUI** | 3000 | Chat UI for Ollama |
| **ChromaDB** | 8000 | Vector database |
| **LiteLLM** | 4000 | Unified LLM proxy |
| **JupyterLab** | 8888 | AI notebook server |

### `docker-compose.trading.yml`
Trading infrastructure stack:

```bash
docker compose -f ~/trading/docker-compose.trading.yml up -d
```

| Service | Port | Description |
|---|---|---|
| **PostgreSQL** | 5432 | Trade history & strategies |
| **Redis** | 6379 | Cache & pub/sub |
| **InfluxDB** | 8086 | Market time-series data |
| **Grafana** | 3001 | Dashboard & alerts |
| **Freqtrade** | 8080 | Trading bot API |
| **JupyterLab** | 8889 | Research notebooks |

---

## 🗂️ Directory Structure

After running `elite-setup.sh`, your home directory looks like:

```
~/
├── projects/               # Git repos
├── code/                   # Code projects
├── tools/                  # CLI tools and binaries
├── scripts/                # Personal scripts
├── research/               # General research notes
│
├── ai/
│   ├── notebooks/          # Jupyter notebooks
│   ├── models/             # Downloaded model weights
│   ├── research/           # AI research projects
│   ├── frameworks/         # AutoGPT, CrewAI, etc.
│   ├── research-agent.py   # Web search + arXiv agent
│   ├── coding-agent.py     # File read/write + test agent
│   └── docker-compose.ai.yml
│
├── trading/
│   ├── freqtrade/          # Trading bot config & strategies
│   ├── research/           # Analysis notebooks
│   ├── strategies/         # Custom strategy files
│   ├── data/               # Historical OHLCV data
│   ├── scripts/            # fetch-data.py, backtest.sh
│   ├── dashboard/          # Streamlit app
│   └── docker-compose.trading.yml
│
└── security/
    ├── wordlists/          # rockyou.txt and other lists
    ├── tools/              # Custom exploitation tools
    ├── ctf/                # CTF challenge workspaces
    ├── reports/            # Pentest report templates
    └── scripts/            # scan-quick.sh, enum-web.sh, recon.sh
```

---

## 🔑 Key Aliases

All aliases are defined in `wsl-setup/dotfiles/.zshrc`.

### AI & Coding

| Alias | Command | Description |
|---|---|---|
| `ai`, `ask` | `claude` | Claude Code CLI |
| `cx` | `codex` | OpenAI Codex CLI |
| `aider` | `aider` | AI pair programming |
| `bb` | open Blackbox web | Blackbox AI web UI |
| `bblab` | open Blackbox Lab | Blackbox Lab IDE |
| `jup` | `jupyter lab` | Launch JupyterLab |
| `ollama-start` | start Ollama server | Local LLM runtime |

### Git

| Alias | Expands to |
|---|---|
| `gs` | `git status` |
| `ga` | `git add` |
| `gaa` | `git add --all` |
| `gc` | `git commit` |
| `gp` | `git push` |
| `gpf` | `git push --force-with-lease` |
| `gl` | `git pull` |
| `gd` | `git diff` |
| `gco` | `git checkout` |
| `gb` | `git branch` |
| `lg` | `git log --oneline --graph --decorate` |

### Trading

| Alias | Description |
|---|---|
| `trade` | `cd ~/trading` + activate venv |
| `tdash` | `streamlit run ~/trading/dashboard/dashboard.py` |
| `freqt` | `cd ~/trading/freqtrade` |
| `market` | `jupyter lab --notebook-dir=~/trading/research` |

### Security

| Alias | Description |
|---|---|
| `ports` | `ss -tlnp` — show listening ports |
| `scanip` | `nmap -sV -sC` quick scan |
| `sqlm` | `sqlmap` with common flags |
| `msf` | `msfconsole` |

### System & Utilities

| Alias | Description |
|---|---|
| `py` | `python3` |
| `pip` | `pip3` |
| `venv` | `python3 -m venv` |
| `ni` | `npm install` |
| `nr` | `npm run` |
| `ns` | `npm start` |
| `dk` | `docker` |
| `dkc` | `docker compose` |
| `dkps` | `docker ps --format "table ..."` |
| `update` | `sudo apt update && sudo apt upgrade -y` |

---

## ✅ Post-Install Checklist

Complete these steps after `elite-setup.sh` finishes:

1. **Restart WSL** (from PowerShell):
   ```powershell
   wsl --shutdown
   ```

2. **Copy `.wslconfig` to Windows home** (from PowerShell):
   ```powershell
   Copy-Item "\\wsl$\Ubuntu\home\<user>\wsl-setup\configs\.wslconfig" "$env:USERPROFILE\.wslconfig"
   wsl --shutdown
   ```

3. **Fill in API keys:**
   ```bash
   nano ~/.config/ai-keys.sh
   source ~/.config/ai-keys.sh
   ```

4. **Set your Git identity:**
   ```bash
   git config --global user.name "Your Name"
   git config --global user.email "you@example.com"
   ```

5. **Authenticate GitHub CLI:**
   ```bash
   gh auth login
   ```

6. **Install tmux plugins** (inside a tmux session):
   ```
   tmux
   # Then press: prefix + I    (capital i)
   ```
   Default prefix is `Ctrl-a`.

7. **Start the AI stack:**
   ```bash
   docker compose -f ~/ai/docker-compose.ai.yml up -d
   # Open WebUI → http://localhost:3000
   # JupyterLab  → http://localhost:8888
   ```

8. **Start the trading stack:**
   ```bash
   docker compose -f ~/trading/docker-compose.trading.yml up -d
   # Grafana     → http://localhost:3001
   # Freqtrade   → http://localhost:8080
   ```

9. **Run your first AI research query:**
   ```bash
   python ~/ai/research-agent.py "Summarize the latest papers on agentic AI systems"
   ```

---

## 🛠️ Troubleshooting

**Zsh not set as default shell after install:**
```bash
chsh -s $(which zsh)
# Then log out and back in
```

**Docker permission denied:**
```bash
sudo usermod -aG docker $USER
# Log out and back in, or:
newgrp docker
```

**pyenv / nvm not found in new shell:**
```bash
source ~/.zshrc
```

**Ollama GPU not detected:**
```bash
# Ensure WSL2 GPU passthrough is enabled
# Check: https://docs.microsoft.com/en-us/windows/wsl/tutorials/gpu-compute
ollama run llama3.2   # will still work on CPU
```

**`.wslconfig` changes not applied:**
```powershell
# From PowerShell — must fully shut down WSL
wsl --shutdown
# Wait 8 seconds, then reopen WSL
```

---

## 📦 Updating

Re-run any individual module to update it:

```bash
bash elite-setup.sh --module 03-languages   # update language runtimes
bash elite-setup.sh --module 06-ai-agents   # update AI tools
bash elite-setup.sh --module 04-dev-tools   # update dev tools
```

Or pull and re-run the full setup — all modules are idempotent:

```bash
git pull && bash elite-setup.sh
```
