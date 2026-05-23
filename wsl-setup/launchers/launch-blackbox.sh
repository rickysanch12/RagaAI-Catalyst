#!/usr/bin/env bash
# Blackbox AI launcher
# Tries: installed CLI, VS Code extension, then opens blackbox.lab in browser

BLACKBOX_CLI=""

# Check common install paths
for p in "$HOME/.blackbox/bin/blackbox" /usr/local/bin/blackbox /opt/blackbox/blackbox; do
    [ -x "$p" ] && BLACKBOX_CLI="$p" && break
done
command -v blackbox &>/dev/null && BLACKBOX_CLI="blackbox"

WORK_DIR="${BLACKBOX_WORK_DIR:-$HOME}"
[ -n "$1" ] && WORK_DIR="$1"

if [ -n "$BLACKBOX_CLI" ]; then
    # Open in terminal with blackbox CLI
    for t in gnome-terminal konsole xfce4-terminal wezterm kitty alacritty xterm; do
        if command -v "$t" &>/dev/null; then
            case "$t" in
                gnome-terminal) gnome-terminal --working-directory="$WORK_DIR" -- bash -c "blackbox; exec bash" ;;
                konsole) konsole --workdir "$WORK_DIR" -e bash -c "blackbox; exec bash" ;;
                wezterm) wezterm start --cwd "$WORK_DIR" -- bash -c "blackbox; exec bash" ;;
                kitty) kitty --directory "$WORK_DIR" bash -c "blackbox; exec bash" ;;
                alacritty) alacritty --working-directory "$WORK_DIR" -e bash -c "blackbox; exec bash" ;;
                xterm) xterm -e "bash -c 'cd $WORK_DIR && blackbox; exec bash'" ;;
                xfce4-terminal) xfce4-terminal --working-directory="$WORK_DIR" -e "bash -c 'blackbox; exec bash'" ;;
            esac
            exit 0
        fi
    done
fi

# Check for VS Code with Blackbox extension
if command -v code &>/dev/null; then
    code --install-extension blackboxapp.blackbox 2>/dev/null
    code "$WORK_DIR"
    exit 0
fi

# Fall back to blackbox.lab in browser
BLACKBOX_URL="https://www.blackbox.ai/chat"
for browser in xdg-open google-chrome chromium-browser firefox; do
    if command -v "$browser" &>/dev/null; then
        "$browser" "$BLACKBOX_URL" &
        exit 0
    fi
done

# WSL: open in Windows browser
if [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
    /mnt/c/Windows/System32/cmd.exe /c "start https://www.blackbox.ai/chat" 2>/dev/null
fi
