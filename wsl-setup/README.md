# WSL Setup & Desktop Shortcuts

Full WSL environment setup with desktop shortcuts for AI coding tools.

## Desktop Shortcuts

| App | Description |
|-----|-------------|
| **Claude Code** | Anthropic Claude Code CLI (`claude`) |
| **Blackbox AI** | Blackbox AI coding assistant |
| **Blackbox Lab** | Blackbox AI Lab online IDE |
| **OpenAI Codex** | OpenAI Codex CLI (`codex`) |
| **OpenClaw** | OpenClaw game engine |

## Quick Start (WSL)

```bash
# Run the full WSL setup (installs everything)
bash wsl-setup/setup-wsl.sh

# Or install just Blackbox AI
bash wsl-setup/install-blackbox.sh
```

## Manual Desktop Shortcut Install

```bash
# Copy .desktop files to your applications folder
mkdir -p ~/.local/share/applications ~/Desktop
cp wsl-setup/desktop/*.desktop ~/.local/share/applications/
cp wsl-setup/desktop/*.desktop ~/Desktop/
chmod +x ~/Desktop/*.desktop

# Copy launchers
mkdir -p ~/.local/bin/launchers
cp wsl-setup/launchers/*.sh ~/.local/bin/launchers/
chmod +x ~/.local/bin/launchers/*.sh

# Update desktop database
update-desktop-database ~/.local/share/applications/
```

## WSL Config

Copy `.wslconfig` to your Windows home folder (`C:\Users\<YourUser>\.wslconfig`):

```powershell
# From PowerShell
Copy-Item "\\wsl$\Ubuntu\home\<user>\wsl-setup\.wslconfig" "$env:USERPROFILE\.wslconfig"
wsl --shutdown
```

## Tools Installed / Configured

- **Claude Code** — `claude` CLI
- **OpenAI Codex** — `codex` CLI  
- **Blackbox AI** — web launcher + VS Code extension
- **GitHub CLI** — `gh`
- **Docker** — container runtime
- **Node.js** — via nvm
- **Python 3** — with uv, ruff, black
- **Rust** — via rustup
- **Zsh + Oh My Zsh** — with Powerlevel10k and plugins
- **fzf, ripgrep, bat, fd** — modern CLI tools

## Shell Aliases Added

```bash
ai / ask      → claude
cx            → codex
bb            → blackbox web
bblab         → blackbox.lab web
gs / ga / gc  → git shortcuts
py / venv     → python shortcuts
ni / nr       → npm shortcuts
```
