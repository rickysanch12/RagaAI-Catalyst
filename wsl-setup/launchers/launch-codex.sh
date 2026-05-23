#!/usr/bin/env bash
# OpenAI Codex CLI launcher

WORK_DIR="${CODEX_WORK_DIR:-$HOME}"
[ -n "$1" ] && WORK_DIR="$1"

if ! command -v codex &>/dev/null; then
    echo "[codex-launcher] codex not found. Installing..."
    npm install -g @openai/codex
fi

for t in gnome-terminal konsole xfce4-terminal wezterm kitty alacritty xterm; do
    if command -v "$t" &>/dev/null; then
        case "$t" in
            gnome-terminal) gnome-terminal --working-directory="$WORK_DIR" -- bash -c "codex; exec bash" ;;
            konsole) konsole --workdir "$WORK_DIR" -e bash -c "codex; exec bash" ;;
            wezterm) wezterm start --cwd "$WORK_DIR" -- bash -c "codex; exec bash" ;;
            kitty) kitty --directory "$WORK_DIR" bash -c "codex; exec bash" ;;
            alacritty) alacritty --working-directory "$WORK_DIR" -e bash -c "codex; exec bash" ;;
            xterm) xterm -e "bash -c 'cd $WORK_DIR && codex; exec bash'" ;;
            xfce4-terminal) xfce4-terminal --working-directory="$WORK_DIR" -e "bash -c 'codex; exec bash'" ;;
        esac
        exit 0
    fi
done

# WSL fallback
if [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
    /mnt/c/Windows/System32/cmd.exe /c "start wt.exe wsl -e codex" 2>/dev/null && exit 0
fi

cd "$WORK_DIR" && codex
