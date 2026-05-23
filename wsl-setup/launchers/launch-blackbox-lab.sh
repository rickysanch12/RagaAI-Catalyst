#!/usr/bin/env bash
# blackbox.lab launcher
# Opens the Blackbox AI Lab platform (AI-powered online IDE)

LAB_URL="https://www.blackbox.ai/lab"

# Check if the Electron app is installed
for p in \
    "$HOME/.local/share/blackbox-lab/blackbox-lab" \
    /opt/blackbox-lab/blackbox-lab \
    /usr/local/bin/blackbox-lab \
    "$HOME/blackbox-lab/blackbox-lab"; do
    if [ -x "$p" ]; then
        "$p" "$@"
        exit 0
    fi
done

# Check Windows install path via WSL
if [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
    WIN_APP=$(find /mnt/c/Users/*/AppData/Local/Programs/blackbox* -name "*.exe" 2>/dev/null | head -1)
    if [ -n "$WIN_APP" ]; then
        "$WIN_APP" &
        exit 0
    fi
    # Also check Desktop shortcut
    WIN_DESKTOP=$(find /mnt/c/Users/*/Desktop -name "*[Bb]lackbox*" 2>/dev/null | head -1)
    if [ -n "$WIN_DESKTOP" ]; then
        /mnt/c/Windows/System32/cmd.exe /c "start \"\" \"$(wslpath -w "$WIN_DESKTOP")\"" 2>/dev/null
        exit 0
    fi
fi

# Fall back to browser
echo "[blackbox-lab] Opening blackbox.lab in browser: $LAB_URL"
for browser in xdg-open google-chrome chromium-browser firefox; do
    if command -v "$browser" &>/dev/null; then
        "$browser" "$LAB_URL" &
        exit 0
    fi
done

# WSL browser fallback
if [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
    /mnt/c/Windows/System32/cmd.exe /c "start $LAB_URL" 2>/dev/null
fi
