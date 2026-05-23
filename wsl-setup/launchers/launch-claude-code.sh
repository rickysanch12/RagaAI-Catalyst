#!/usr/bin/env bash
# Claude Code launcher - opens in terminal
TERM_CMD=""

# Detect available terminal
for t in gnome-terminal konsole xfce4-terminal xterm wezterm kitty alacritty; do
    if command -v "$t" &>/dev/null; then
        TERM_CMD="$t"
        break
    fi
done

# WSL fallback - open via Windows Terminal
if [ -z "$TERM_CMD" ] && [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
    /mnt/c/Windows/System32/cmd.exe /c "start wt.exe wsl -e claude" 2>/dev/null && exit 0
fi

# Detect working dir (prefer last project or home)
WORK_DIR="${CLAUDE_WORK_DIR:-$HOME}"
[ -d "$HOME/projects" ] && WORK_DIR="$HOME/projects"
[ -n "$1" ] && WORK_DIR="$1"

case "$TERM_CMD" in
    gnome-terminal)
        gnome-terminal --working-directory="$WORK_DIR" -- bash -c "claude; exec bash" ;;
    konsole)
        konsole --workdir "$WORK_DIR" -e bash -c "claude; exec bash" ;;
    xfce4-terminal)
        xfce4-terminal --working-directory="$WORK_DIR" -e "bash -c 'claude; exec bash'" ;;
    wezterm)
        wezterm start --cwd "$WORK_DIR" -- bash -c "claude; exec bash" ;;
    kitty)
        kitty --directory "$WORK_DIR" bash -c "claude; exec bash" ;;
    alacritty)
        alacritty --working-directory "$WORK_DIR" -e bash -c "claude; exec bash" ;;
    xterm)
        xterm -e "bash -c 'cd $WORK_DIR && claude; exec bash'" ;;
    *)
        # No GUI terminal — just run directly
        cd "$WORK_DIR" && claude ;;
esac
