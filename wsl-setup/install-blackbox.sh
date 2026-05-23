#!/usr/bin/env bash
# Install Blackbox AI terminal/IDE tools
set -e

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
log()  { echo -e "${GREEN}[✓]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }

echo "=== Blackbox AI Setup ==="

# 1. Try Blackbox CLI via their installer
BLACKBOX_INSTALL_URL="https://api.blackbox.ai/install-cli.sh"
if curl -fsSL --connect-timeout 5 "$BLACKBOX_INSTALL_URL" -o /tmp/bb-install.sh 2>/dev/null; then
    bash /tmp/bb-install.sh && log "Blackbox CLI installed via official installer" && exit 0
fi

# 2. Try pip install
pip3 install --user blackbox-ai 2>/dev/null && \
    log "Blackbox AI installed via pip" && exit 0

# 3. Set up VS Code extension
if command -v code &>/dev/null; then
    code --install-extension blackboxapp.blackbox --force
    log "Blackbox VS Code extension installed"
fi

# 4. Create a web launcher wrapper
cat > /usr/local/bin/blackbox <<'BBSCRIPT'
#!/usr/bin/env bash
# Blackbox AI web launcher
URL="https://www.blackbox.ai/chat"
echo "Opening Blackbox AI: $URL"
for b in xdg-open google-chrome chromium-browser firefox; do
    command -v "$b" &>/dev/null && exec "$b" "$URL"
done
if [ -f /proc/sys/fs/binfmt_misc/WSLInterop ]; then
    /mnt/c/Windows/System32/cmd.exe /c "start $URL"
fi
BBSCRIPT
chmod +x /usr/local/bin/blackbox
log "Blackbox web launcher created at /usr/local/bin/blackbox"

echo ""
warn "For the full Blackbox desktop app, download from:"
warn "  https://www.blackbox.ai/download"
warn "For VS Code extension: blackboxapp.blackbox"
