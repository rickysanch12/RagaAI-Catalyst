#!/usr/bin/env bash
# OpenClaw launcher
# OpenClaw is an open-source reimplementation of the Claw platformer engine
# Repo: https://github.com/pjasicek/OpenClaw

OPENCLAW_BIN=""
WORK_DIR="${HOME}"

# Check common install/build locations
for p in /usr/local/bin/openclaw /opt/openclaw/openclaw "$HOME/openclaw/build/openclaw" "$HOME/.local/bin/openclaw"; do
    [ -x "$p" ] && OPENCLAW_BIN="$p" && break
done
command -v openclaw &>/dev/null && OPENCLAW_BIN="openclaw"

if [ -z "$OPENCLAW_BIN" ]; then
    echo "[openclaw-launcher] OpenClaw not found."
    echo "To install OpenClaw, run: /usr/local/bin/launchers/install-openclaw.sh"

    # Offer to open GitHub repo in browser
    OPENCLAW_URL="https://github.com/pjasicek/OpenClaw"
    for browser in xdg-open google-chrome chromium-browser firefox; do
        command -v "$browser" &>/dev/null && "$browser" "$OPENCLAW_URL" & exit 0
    done
    if [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
        /mnt/c/Windows/System32/cmd.exe /c "start $OPENCLAW_URL" 2>/dev/null
    fi
    exit 1
fi

"$OPENCLAW_BIN" "$@"
