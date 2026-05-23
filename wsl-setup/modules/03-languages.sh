#!/usr/bin/env bash
# =============================================================================
# 03-languages.sh — Language Runtimes & DevOps Tools
# WSL2 Ubuntu Developer Environment Bootstrap
# Node.js (nvm), Python (pyenv), Rust, Go, Java 21, Ruby (rbenv),
# Docker + Compose, GitHub CLI, kubectl, helm, Terraform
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
# Target user resolution
# ---------------------------------------------------------------------------
if [[ $EUID -eq 0 ]]; then
    TARGET_USER="${SUDO_USER:-root}"
else
    TARGET_USER="$USER"
fi
TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)

run_as_user() {
    if [[ $EUID -eq 0 ]]; then
        sudo -u "$TARGET_USER" env HOME="$TARGET_HOME" \
            PATH="$TARGET_HOME/.cargo/bin:$TARGET_HOME/.local/bin:/usr/local/go/bin:$PATH" \
            "$@"
    else
        "$@"
    fi
}

export DEBIAN_FRONTEND=noninteractive

# Summary tracking
INSTALLED=()
SKIPPED=()
FAILED=()

mark_installed() { INSTALLED+=("$1"); }
mark_skipped()   { SKIPPED+=("$1"); }
mark_failed()    { FAILED+=("$1"); log_warn "Failed to install: $1"; }

# ---------------------------------------------------------------------------
# 1. Node.js via nvm
# ---------------------------------------------------------------------------
log_section "1 · Node.js (nvm)"

NVM_DIR="$TARGET_HOME/.nvm"

if [[ -d "$NVM_DIR" ]]; then
    log_ok "nvm already installed at ${NVM_DIR}."
    mark_skipped "nvm"
else
    log_info "Installing nvm …"
    NVM_INSTALL_URL="https://raw.githubusercontent.com/nvm-sh/nvm/HEAD/install.sh"
    run_as_user bash -c "$(curl -fsSL $NVM_INSTALL_URL)"
    log_ok "nvm installed."
    mark_installed "nvm"
fi

# Source nvm in this shell session
export NVM_DIR="$TARGET_HOME/.nvm"
# shellcheck disable=SC1091
[[ -s "$NVM_DIR/nvm.sh" ]] && source "$NVM_DIR/nvm.sh"

if command -v nvm &>/dev/null || [[ -s "$NVM_DIR/nvm.sh" ]]; then
    source "$NVM_DIR/nvm.sh"

    if nvm ls --no-colors 2>/dev/null | grep -q "lts"; then
        log_ok "Node.js LTS already installed via nvm."
        mark_skipped "node-lts"
    else
        log_info "Installing Node.js LTS …"
        run_as_user bash -c "source '$NVM_DIR/nvm.sh' && nvm install --lts && nvm use --lts && nvm alias default 'lts/*'"
        log_ok "Node.js LTS installed."
        mark_installed "node-lts"
    fi

    log_info "Installing global npm packages …"
    NPM_GLOBALS=(
        nodemon
        ts-node
        typescript
        prettier
        eslint
        pnpm
        yarn
    )
    for pkg in "${NPM_GLOBALS[@]}"; do
        if run_as_user bash -c "source '$NVM_DIR/nvm.sh' && npm list -g '$pkg' --depth=0" &>/dev/null; then
            log_ok "  npm global already installed: $pkg"
        else
            run_as_user bash -c "source '$NVM_DIR/nvm.sh' && npm install -g '$pkg'" 2>/dev/null \
                && log_ok "  Installed: $pkg" \
                || log_warn "  Could not install npm global: $pkg"
        fi
    done

    # Bun — fast JS runtime
    if ! run_as_user bash -c 'command -v bun' &>/dev/null; then
        log_info "Installing bun …"
        run_as_user bash -c "$(curl -fsSL https://bun.sh/install)" 2>/dev/null \
            && log_ok "bun installed." \
            && mark_installed "bun" \
            || { log_warn "bun install failed."; mark_failed "bun"; }
    else
        log_ok "bun already installed."
        mark_skipped "bun"
    fi
else
    log_warn "nvm not accessible in current shell — skipping Node.js installation."
    mark_failed "node-lts"
fi

# ---------------------------------------------------------------------------
# 2. Python via pyenv
# ---------------------------------------------------------------------------
log_section "2 · Python (pyenv)"

PYENV_ROOT="$TARGET_HOME/.pyenv"

# Install pyenv dependencies
log_info "Installing pyenv build dependencies …"
if [[ $EUID -eq 0 ]]; then
    apt-get install -y -qq \
        make libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev \
        llvm libncursesw5-dev xz-utils tk-dev libxml2-dev libxmlsec1-dev \
        libffi-dev liblzma-dev 2>/dev/null || true
else
    sudo apt-get install -y -qq \
        make libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev \
        llvm libncursesw5-dev xz-utils tk-dev libxml2-dev libxmlsec1-dev \
        libffi-dev liblzma-dev 2>/dev/null || true
fi

if [[ -d "$PYENV_ROOT" ]]; then
    log_ok "pyenv already installed at ${PYENV_ROOT}."
    mark_skipped "pyenv"
    # Update pyenv
    run_as_user bash -c "cd '$PYENV_ROOT' && git pull --ff-only -q" 2>/dev/null || true
else
    log_info "Installing pyenv …"
    run_as_user bash -c "$(curl -fsSL https://pyenv.run)"
    log_ok "pyenv installed."
    mark_installed "pyenv"
fi

# Activate pyenv in this session
export PYENV_ROOT="$TARGET_HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init --path)" 2>/dev/null || true
eval "$(pyenv init -)" 2>/dev/null || true

# Determine latest Python 3.11+
DESIRED_PY_VERSION="${PYTHON_VERSION:-}"
if [[ -z "$DESIRED_PY_VERSION" ]]; then
    DESIRED_PY_VERSION=$(run_as_user bash -c \
        "export PYENV_ROOT='$PYENV_ROOT'; export PATH='\$PYENV_ROOT/bin:\$PATH'; eval \"\$(pyenv init --path)\"; pyenv install --list 2>/dev/null | grep -E '^\s+3\.(11|12|13)\.[0-9]+$' | tail -1 | tr -d ' '" 2>/dev/null || echo "3.12.0")
fi
DESIRED_PY_VERSION="${DESIRED_PY_VERSION:-3.12.0}"
log_info "Target Python version: $DESIRED_PY_VERSION"

if run_as_user bash -c "export PYENV_ROOT='$PYENV_ROOT'; export PATH='\$PYENV_ROOT/bin:\$PATH'; eval \"\$(pyenv init --path)\"; pyenv versions --bare 2>/dev/null | grep -q '^${DESIRED_PY_VERSION}$'"; then
    log_ok "Python ${DESIRED_PY_VERSION} already installed via pyenv."
    mark_skipped "python-${DESIRED_PY_VERSION}"
else
    log_info "Installing Python ${DESIRED_PY_VERSION} (this may take a few minutes) …"
    if run_as_user bash -c \
        "export PYENV_ROOT='$PYENV_ROOT'; export PATH='\$PYENV_ROOT/bin:\$PATH'; eval \"\$(pyenv init --path)\"; pyenv install '$DESIRED_PY_VERSION' 2>&1"; then
        run_as_user bash -c \
            "export PYENV_ROOT='$PYENV_ROOT'; export PATH='\$PYENV_ROOT/bin:\$PATH'; eval \"\$(pyenv init --path)\"; pyenv global '$DESIRED_PY_VERSION'"
        log_ok "Python ${DESIRED_PY_VERSION} installed and set as global."
        mark_installed "python-${DESIRED_PY_VERSION}"
    else
        log_warn "Python ${DESIRED_PY_VERSION} install failed — falling back to system Python."
        mark_failed "python-${DESIRED_PY_VERSION}"
    fi
fi

log_info "Installing Python packages …"
PY_PACKAGES=(
    pip setuptools wheel
    pipx
    uv
    poetry
    ipython
    jupyter
    black
    ruff
    mypy
    isort
    httpx
    rich
    typer
    pydantic
    requests
)

for pypkg in "${PY_PACKAGES[@]}"; do
    if run_as_user bash -c \
        "export PYENV_ROOT='$PYENV_ROOT'; export PATH='\$PYENV_ROOT/bin:\$PATH'; eval \"\$(pyenv init --path)\"; pip3 show '$pypkg'" &>/dev/null; then
        log_ok "  Already installed: $pypkg"
    else
        run_as_user bash -c \
            "export PYENV_ROOT='$PYENV_ROOT'; export PATH='\$PYENV_ROOT/bin:\$PATH'; eval \"\$(pyenv init --path)\"; pip3 install --quiet --upgrade '$pypkg'" 2>/dev/null \
            && log_ok "  Installed: $pypkg" \
            || log_warn "  Could not install: $pypkg"
    fi
done

# ---------------------------------------------------------------------------
# 3. Rust via rustup
# ---------------------------------------------------------------------------
log_section "3 · Rust (rustup)"

if command -v rustup &>/dev/null || [[ -f "$TARGET_HOME/.cargo/bin/rustup" ]]; then
    log_ok "Rust already installed."
    mark_skipped "rust"
    run_as_user bash -c "source '$TARGET_HOME/.cargo/env' 2>/dev/null; rustup update stable" \
        && log_ok "Rust stable updated." || log_warn "rustup update failed."
else
    log_info "Installing Rust via rustup …"
    run_as_user bash -c "$(curl -fsSL https://sh.rustup.rs) -s -- -y --default-toolchain stable"
    log_ok "Rust (stable) installed."
    mark_installed "rust-stable"
fi

# Source cargo
export PATH="$TARGET_HOME/.cargo/bin:$PATH"

# Install nightly
if run_as_user bash -c "source '$TARGET_HOME/.cargo/env' 2>/dev/null; rustup toolchain list 2>/dev/null | grep -q nightly"; then
    log_ok "Rust nightly already installed."
else
    log_info "Installing Rust nightly …"
    run_as_user bash -c "source '$TARGET_HOME/.cargo/env' 2>/dev/null; rustup toolchain install nightly" \
        && log_ok "Rust nightly installed." || log_warn "Rust nightly install failed."
fi

# Cargo tools
CARGO_TOOLS=(cargo-watch cargo-edit cargo-expand sccache)
for ctool in "${CARGO_TOOLS[@]}"; do
    if run_as_user bash -c "source '$TARGET_HOME/.cargo/env' 2>/dev/null; cargo install --list 2>/dev/null | grep -q '^${ctool} '"; then
        log_ok "  Cargo tool already installed: $ctool"
    else
        log_info "  Installing cargo tool: $ctool …"
        run_as_user bash -c "source '$TARGET_HOME/.cargo/env' 2>/dev/null; cargo install '$ctool' 2>/dev/null" \
            && log_ok "  Installed: $ctool" \
            || log_warn "  Could not install: $ctool"
    fi
done

# ---------------------------------------------------------------------------
# 4. Go (official tarball)
# ---------------------------------------------------------------------------
log_section "4 · Go (official tarball)"

GOROOT="/usr/local/go"

if [[ -d "$GOROOT" ]]; then
    INSTALLED_GO=$(${GOROOT}/bin/go version 2>/dev/null | awk '{print $3}' | tr -d 'go' || echo "0")
    log_ok "Go already installed: go${INSTALLED_GO}"
    mark_skipped "go"
else
    log_info "Fetching latest Go version …"
    GO_LATEST=$(curl -fsSL "https://go.dev/VERSION?m=text" 2>/dev/null | head -1 || echo "go1.22.0")
    GO_VERSION="${GO_LATEST#go}"
    GO_TAR="go${GO_VERSION}.linux-amd64.tar.gz"
    GO_URL="https://dl.google.com/go/${GO_TAR}"

    log_info "Downloading Go ${GO_VERSION} …"
    curl -fsSL "$GO_URL" -o "/tmp/${GO_TAR}"

    log_info "Installing Go to ${GOROOT} …"
    if [[ $EUID -eq 0 ]]; then
        rm -rf "$GOROOT"
        tar -C /usr/local -xzf "/tmp/${GO_TAR}"
    else
        sudo rm -rf "$GOROOT"
        sudo tar -C /usr/local -xzf "/tmp/${GO_TAR}"
    fi
    rm -f "/tmp/${GO_TAR}"

    export PATH="$GOROOT/bin:$PATH"
    log_ok "Go ${GO_VERSION} installed at ${GOROOT}."
    mark_installed "go-${GO_VERSION}"
fi

# ---------------------------------------------------------------------------
# 5. Java 21 LTS (OpenJDK)
# ---------------------------------------------------------------------------
log_section "5 · Java 21 LTS (OpenJDK)"

if java -version 2>&1 | grep -q "21\\."; then
    log_ok "Java 21 already installed."
    mark_skipped "java-21"
else
    log_info "Installing OpenJDK 21 …"
    if [[ $EUID -eq 0 ]]; then
        apt-get install -y -qq openjdk-21-jdk openjdk-21-jre 2>/dev/null \
            && log_ok "OpenJDK 21 installed." && mark_installed "java-21" \
            || { log_warn "openjdk-21-jdk not in repo — trying 17 fallback."; \
                 apt-get install -y -qq openjdk-17-jdk 2>/dev/null \
                     && log_ok "OpenJDK 17 installed (fallback)." && mark_installed "java-17" \
                     || mark_failed "java"; }
    else
        sudo apt-get install -y -qq openjdk-21-jdk openjdk-21-jre 2>/dev/null \
            && log_ok "OpenJDK 21 installed." && mark_installed "java-21" \
            || { log_warn "openjdk-21-jdk not in repo — trying 17 fallback."; \
                 sudo apt-get install -y -qq openjdk-17-jdk 2>/dev/null \
                     && log_ok "OpenJDK 17 installed (fallback)." && mark_installed "java-17" \
                     || mark_failed "java"; }
    fi
fi

# ---------------------------------------------------------------------------
# 6. Ruby via rbenv
# ---------------------------------------------------------------------------
log_section "6 · Ruby (rbenv)"

RBENV_ROOT="$TARGET_HOME/.rbenv"

if [[ $EUID -eq 0 ]]; then
    apt-get install -y -qq libreadline-dev 2>/dev/null || true
else
    sudo apt-get install -y -qq libreadline-dev 2>/dev/null || true
fi

if [[ -d "$RBENV_ROOT" ]]; then
    log_ok "rbenv already installed at ${RBENV_ROOT}."
    mark_skipped "rbenv"
else
    log_info "Installing rbenv …"
    run_as_user git clone --depth=1 https://github.com/rbenv/rbenv.git "$RBENV_ROOT"
    run_as_user mkdir -p "$RBENV_ROOT/plugins"
    run_as_user git clone --depth=1 https://github.com/rbenv/ruby-build.git \
        "$RBENV_ROOT/plugins/ruby-build"
    log_ok "rbenv installed."
    mark_installed "rbenv"
fi

export PATH="$RBENV_ROOT/bin:$PATH"
eval "$(rbenv init -)" 2>/dev/null || true

RUBY_LATEST=$(run_as_user bash -c \
    "export PATH='$RBENV_ROOT/bin:\$PATH'; eval \"\$(rbenv init -)\"; rbenv install --list-all 2>/dev/null | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | tail -1 | tr -d ' '" 2>/dev/null || echo "3.3.0")
log_info "Latest Ruby: $RUBY_LATEST"

if run_as_user bash -c \
    "export PATH='$RBENV_ROOT/bin:\$PATH'; eval \"\$(rbenv init -)\"; rbenv versions --bare 2>/dev/null | grep -q '^${RUBY_LATEST}$'"; then
    log_ok "Ruby ${RUBY_LATEST} already installed via rbenv."
    mark_skipped "ruby-${RUBY_LATEST}"
else
    log_info "Installing Ruby ${RUBY_LATEST} (this may take several minutes) …"
    run_as_user bash -c \
        "export PATH='$RBENV_ROOT/bin:\$PATH'; eval \"\$(rbenv init -)\"; rbenv install '$RUBY_LATEST' 2>&1" \
        && run_as_user bash -c \
            "export PATH='$RBENV_ROOT/bin:\$PATH'; eval \"\$(rbenv init -)\"; rbenv global '$RUBY_LATEST'" \
        && log_ok "Ruby ${RUBY_LATEST} installed." \
        && mark_installed "ruby-${RUBY_LATEST}" \
        || { log_warn "Ruby ${RUBY_LATEST} install failed."; mark_failed "ruby"; }
fi

# ---------------------------------------------------------------------------
# 7. Docker + Docker Compose v2
# ---------------------------------------------------------------------------
log_section "7 · Docker + Docker Compose v2"

if command -v docker &>/dev/null; then
    log_ok "Docker already installed: $(docker --version)"
    mark_skipped "docker"
else
    log_info "Installing Docker (official script) …"
    curl -fsSL https://get.docker.com | \
        if [[ $EUID -eq 0 ]]; then sh; else sudo sh; fi
    log_ok "Docker installed."
    mark_installed "docker"
fi

# Add user to docker group
if getent group docker &>/dev/null; then
    if id -nG "$TARGET_USER" | grep -qw docker; then
        log_ok "${TARGET_USER} already in docker group."
    else
        if [[ $EUID -eq 0 ]]; then
            usermod -aG docker "$TARGET_USER"
        else
            sudo usermod -aG docker "$TARGET_USER"
        fi
        log_ok "Added ${TARGET_USER} to docker group. (Re-login required)"
    fi
fi

# Docker Compose v2
if docker compose version &>/dev/null 2>&1; then
    log_ok "Docker Compose v2 available: $(docker compose version)"
else
    log_info "Installing Docker Compose v2 plugin …"
    COMPOSE_VER=$(curl -fsSL https://api.github.com/repos/docker/compose/releases/latest \
        | jq -r '.tag_name' 2>/dev/null || echo "v2.24.0")
    COMPOSE_URL="https://github.com/docker/compose/releases/download/${COMPOSE_VER}/docker-compose-linux-x86_64"
    COMPOSE_DIR="$TARGET_HOME/.docker/cli-plugins"
    run_as_user mkdir -p "$COMPOSE_DIR"
    curl -fsSL "$COMPOSE_URL" -o "$COMPOSE_DIR/docker-compose"
    chmod +x "$COMPOSE_DIR/docker-compose"
    log_ok "Docker Compose v2 installed."
    mark_installed "docker-compose-v2"
fi

# ---------------------------------------------------------------------------
# 8. GitHub CLI (gh)
# ---------------------------------------------------------------------------
log_section "8 · GitHub CLI (gh)"

if command -v gh &>/dev/null; then
    log_ok "GitHub CLI already installed: $(gh --version | head -1)"
    mark_skipped "gh"
else
    log_info "Adding GitHub CLI apt repository …"
    if [[ $EUID -eq 0 ]]; then
        curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
            | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
        chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] \
https://cli.github.com/packages stable main" \
            | tee /etc/apt/sources.list.d/github-cli.list
        apt-get update -qq
        apt-get install -y -qq gh
    else
        curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
            | sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
        sudo chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] \
https://cli.github.com/packages stable main" \
            | sudo tee /etc/apt/sources.list.d/github-cli.list
        sudo apt-get update -qq
        sudo apt-get install -y -qq gh
    fi
    log_ok "GitHub CLI installed: $(gh --version | head -1)"
    mark_installed "gh"
fi

# ---------------------------------------------------------------------------
# 9. kubectl
# ---------------------------------------------------------------------------
log_section "9 · kubectl"

if command -v kubectl &>/dev/null; then
    log_ok "kubectl already installed: $(kubectl version --client --short 2>/dev/null || kubectl version --client 2>/dev/null | head -1)"
    mark_skipped "kubectl"
else
    log_info "Installing kubectl …"
    K8S_VER=$(curl -fsSL https://dl.k8s.io/release/stable.txt 2>/dev/null || echo "v1.29.0")
    KUBECTL_URL="https://dl.k8s.io/release/${K8S_VER}/bin/linux/amd64/kubectl"
    curl -fsSL "$KUBECTL_URL" -o /tmp/kubectl
    if [[ $EUID -eq 0 ]]; then
        install -o root -g root -m 0755 /tmp/kubectl /usr/local/bin/kubectl
    else
        sudo install -o root -g root -m 0755 /tmp/kubectl /usr/local/bin/kubectl
    fi
    rm -f /tmp/kubectl
    log_ok "kubectl installed: $(kubectl version --client --short 2>/dev/null | head -1)"
    mark_installed "kubectl"
fi

# ---------------------------------------------------------------------------
# 10. Helm
# ---------------------------------------------------------------------------
log_section "10 · Helm"

if command -v helm &>/dev/null; then
    log_ok "Helm already installed: $(helm version --short 2>/dev/null)"
    mark_skipped "helm"
else
    log_info "Installing Helm …"
    curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | \
        if [[ $EUID -eq 0 ]]; then bash; else sudo bash; fi
    log_ok "Helm installed: $(helm version --short)"
    mark_installed "helm"
fi

# ---------------------------------------------------------------------------
# 11. Terraform
# ---------------------------------------------------------------------------
log_section "11 · Terraform"

if command -v terraform &>/dev/null; then
    log_ok "Terraform already installed: $(terraform version | head -1)"
    mark_skipped "terraform"
else
    log_info "Adding HashiCorp apt repository …"
    if [[ $EUID -eq 0 ]]; then
        curl -fsSL https://apt.releases.hashicorp.com/gpg \
            | gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
        echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
            | tee /etc/apt/sources.list.d/hashicorp.list
        apt-get update -qq
        apt-get install -y -qq terraform
    else
        curl -fsSL https://apt.releases.hashicorp.com/gpg \
            | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
        echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
            | sudo tee /etc/apt/sources.list.d/hashicorp.list
        sudo apt-get update -qq
        sudo apt-get install -y -qq terraform
    fi
    log_ok "Terraform installed: $(terraform version | head -1)"
    mark_installed "terraform"
fi

# ---------------------------------------------------------------------------
# Completion Summary
# ---------------------------------------------------------------------------
log_section "03-languages.sh — Complete"

echo -e "  ${GREEN}Installed:${RESET}"
for item in "${INSTALLED[@]}"; do
    echo -e "    ${GREEN}✔${RESET}  $item"
done

if [[ ${#SKIPPED[@]} -gt 0 ]]; then
    echo -e "  ${BLUE}Already present (skipped):${RESET}"
    for item in "${SKIPPED[@]}"; do
        echo -e "    ${BLUE}→${RESET}  $item"
    done
fi

if [[ ${#FAILED[@]} -gt 0 ]]; then
    echo -e "  ${YELLOW}Failed / partial:${RESET}"
    for item in "${FAILED[@]}"; do
        echo -e "    ${YELLOW}⚠${RESET}  $item"
    done
fi

echo ""
log_warn "Docker: re-login or run 'newgrp docker' for group membership to take effect."
log_ok "Run next: sudo bash 04-dev-tools.sh"
echo ""
