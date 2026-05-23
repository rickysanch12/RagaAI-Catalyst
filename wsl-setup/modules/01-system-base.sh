#!/usr/bin/env bash
# =============================================================================
# 01-system-base.sh — System Base Setup
# WSL2 Ubuntu Developer Environment Bootstrap
# Runs apt update/upgrade, installs comprehensive packages, sets locale,
# and creates standard project directories.
# =============================================================================

set -euo pipefail
IFS=$'\n\t'

# ---------------------------------------------------------------------------
# Colored logging helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${RESET}  $*"; }
log_ok()      { echo -e "${GREEN}[✔]${RESET}    $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
log_error()   { echo -e "${RED}[✘]${RESET}    $*" >&2; }
log_section() {
    echo -e "\n${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}"
    echo -e "${BOLD}${CYAN}  $*${RESET}"
    echo -e "${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}\n"
}

# ---------------------------------------------------------------------------
# Error trap
# ---------------------------------------------------------------------------
trap 'log_error "Script failed at line ${LINENO}. Exit code: $?"; exit 1' ERR

# ---------------------------------------------------------------------------
# Guard: must run as root / via sudo
# ---------------------------------------------------------------------------
if [[ $EUID -ne 0 ]]; then
    log_error "Please run this script with sudo: sudo bash $0"
    exit 1
fi

# ---------------------------------------------------------------------------
# Environment flags
# ---------------------------------------------------------------------------
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a          # suppress needrestart interactive prompts

# Determine the real (non-root) user even when running under sudo
REAL_USER="${SUDO_USER:-${USER}}"
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)

# ---------------------------------------------------------------------------
# 1. System Update & Upgrade
# ---------------------------------------------------------------------------
log_section "1 · System Update & Upgrade"

log_info "Running apt-get update …"
apt-get update -qq

log_info "Running apt-get upgrade …"
apt-get upgrade -y -qq \
    -o Dpkg::Options::="--force-confdef" \
    -o Dpkg::Options::="--force-confold"

log_ok "System packages up to date."

# ---------------------------------------------------------------------------
# 2. Install Comprehensive Base Packages
# ---------------------------------------------------------------------------
log_section "2 · Installing Base Packages"

BASE_PACKAGES=(
    # ── Essentials ──────────────────────────────────────────────────────────
    curl wget git unzip zip tar

    # ── Data / text processing ──────────────────────────────────────────────
    jq yq

    # ── Clipboard (WSL ↔ Windows) ───────────────────────────────────────────
    xclip xsel

    # ── Certificates & repository management ────────────────────────────────
    ca-certificates gnupg lsb-release
    software-properties-common apt-transport-https

    # ── Build toolchain ─────────────────────────────────────────────────────
    build-essential cmake cmake-extras pkg-config

    # ── Development libraries ───────────────────────────────────────────────
    libssl-dev libffi-dev zlib1g-dev libbz2-dev
    libreadline-dev libsqlite3-dev
    libncurses5-dev libncursesw5-dev
    libxml2-dev libxslt1-dev
    libjpeg-dev libpng-dev

    # ── Networking ──────────────────────────────────────────────────────────
    net-tools iputils-ping dnsutils
    ncat socat netcat-openbsd
    tcpdump iproute2 lsof

    # ── Debugging / tracing ─────────────────────────────────────────────────
    strace ltrace

    # ── System monitors ─────────────────────────────────────────────────────
    htop btop sysstat iotop

    # ── Terminal multiplexers & shells ──────────────────────────────────────
    tmux screen zsh fish bash-completion

    # ── Fonts ───────────────────────────────────────────────────────────────
    fonts-firacode fonts-noto-color-emoji

    # ── WSL / desktop integration ───────────────────────────────────────────
    wslu xdg-utils desktop-file-utils

    # ── Security / network recon ────────────────────────────────────────────
    whois traceroute mtr-tiny arp-scan masscan nmap
)

log_info "Installing ${#BASE_PACKAGES[@]} base packages …"

FAILED_PKGS=()
for pkg in "${BASE_PACKAGES[@]}"; do
    if dpkg -s "$pkg" &>/dev/null; then
        log_info "  Already installed: $pkg"
    else
        if apt-get install -y -qq \
            -o Dpkg::Options::="--force-confdef" \
            -o Dpkg::Options::="--force-confold" \
            "$pkg" 2>/dev/null; then
            log_ok "  Installed: $pkg"
        else
            log_warn "  Could not install: $pkg (skipping)"
            FAILED_PKGS+=("$pkg")
        fi
    fi
done

# nvtop is GPU-optional — handle separately
if ! dpkg -s nvtop &>/dev/null; then
    if apt-get install -y -qq nvtop 2>/dev/null; then
        log_ok "  Installed: nvtop"
    else
        log_warn "  nvtop unavailable on this system (no GPU or repo gap) — skipping."
    fi
fi

if [[ ${#FAILED_PKGS[@]} -gt 0 ]]; then
    log_warn "Packages that could not be installed: ${FAILED_PKGS[*]}"
else
    log_ok "All base packages installed successfully."
fi

# ---------------------------------------------------------------------------
# 3. Set Locale to en_US.UTF-8
# ---------------------------------------------------------------------------
log_section "3 · Configuring Locale"

TARGET_LOCALE="en_US.UTF-8"

# Ensure locales package is present
apt-get install -y -qq locales 2>/dev/null || true

# Uncomment (or add) the target locale in locale.gen
if grep -q "^# *en_US.UTF-8" /etc/locale.gen 2>/dev/null; then
    sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
elif ! grep -q "^en_US.UTF-8" /etc/locale.gen 2>/dev/null; then
    echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen
fi

locale-gen en_US.UTF-8
update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 LANGUAGE="en_US:en"

# Persist in /etc/environment for all shells
for var_line in 'LANG=en_US.UTF-8' 'LC_ALL=en_US.UTF-8' 'LANGUAGE=en_US:en'; do
    var_name="${var_line%%=*}"
    if grep -q "^${var_name}=" /etc/environment 2>/dev/null; then
        sed -i "s|^${var_name}=.*|${var_line}|" /etc/environment
    else
        echo "$var_line" >> /etc/environment
    fi
done

export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8
export LANGUAGE="en_US:en"

log_ok "Locale set to ${TARGET_LOCALE}."

# ---------------------------------------------------------------------------
# 4. Create Standard Project Directories
# ---------------------------------------------------------------------------
log_section "4 · Creating Standard Project Directories"

PROJECT_DIRS=(
    "$REAL_HOME/projects"
    "$REAL_HOME/code"
    "$REAL_HOME/tools"
    "$REAL_HOME/scripts"
    "$REAL_HOME/research"
    "$REAL_HOME/trading"
    "$REAL_HOME/security"
    "$REAL_HOME/ai"
    "$REAL_HOME/bin"
)

for dir in "${PROJECT_DIRS[@]}"; do
    if [[ -d "$dir" ]]; then
        log_info "  Already exists: $dir"
    else
        mkdir -p "$dir"
        chown "$REAL_USER:$REAL_USER" "$dir"
        log_ok "  Created: $dir"
    fi
done

# ---------------------------------------------------------------------------
# 5. APT Cleanup
# ---------------------------------------------------------------------------
log_section "5 · Cleaning Up"
apt-get autoremove -y -qq
apt-get autoclean -y -qq
log_ok "APT cache cleaned."

# ---------------------------------------------------------------------------
# Completion Summary
# ---------------------------------------------------------------------------
log_section "01-system-base.sh — Complete"
echo -e "  ${GREEN}✔${RESET}  System updated & upgraded"
echo -e "  ${GREEN}✔${RESET}  Base packages installed (${#BASE_PACKAGES[@]} packages + nvtop)"
echo -e "  ${GREEN}✔${RESET}  Locale: ${TARGET_LOCALE}"
echo -e "  ${GREEN}✔${RESET}  Project dirs created under ${REAL_HOME}"
if [[ ${#FAILED_PKGS[@]} -gt 0 ]]; then
    echo -e "  ${YELLOW}⚠${RESET}   Skipped packages: ${FAILED_PKGS[*]}"
fi
echo ""
log_ok "Run next: sudo bash 02-shell-env.sh"
echo ""
