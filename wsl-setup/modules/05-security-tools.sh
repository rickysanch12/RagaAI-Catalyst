#!/usr/bin/env bash
# =============================================================================
# 05-security-tools.sh — Security research tools setup for WSL2 Ubuntu
# Installs tools for CTF competitions, penetration testing, and security
# research. All tooling is for LEGAL, AUTHORIZED use only.
# =============================================================================
set -euo pipefail

# ---------------------------------------------------------------------------
# Colored logging helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
BOLD='\033[1m'
RESET='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${RESET}  🔵 $*"; }
log_ok()      { echo -e "${GREEN}[  OK]${RESET}  ✅ $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${RESET}  ⚠️  $*"; }
log_error()   { echo -e "${RED}[ERR ]${RESET}  ❌ $*" >&2; }
log_section() {
  echo -e "\n${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}"
  echo -e "${BOLD}${CYAN}  🔐 $*${RESET}"
  echo -e "${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}\n"
}
log_skip()    { echo -e "${MAGENTA}[SKIP]${RESET}  ⏭️  $* (already installed)"; }

# ---------------------------------------------------------------------------
# Error trap
# ---------------------------------------------------------------------------
trap 'log_error "Script failed at line ${LINENO}. Exit code: $?"; exit 1' ERR

# ---------------------------------------------------------------------------
# Environment
# ---------------------------------------------------------------------------
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a

SECURITY_DIR="${HOME}/security"
TOOLS_DIR="${SECURITY_DIR}/tools"
WORDLISTS_DIR="${SECURITY_DIR}/wordlists"
CTF_DIR="${SECURITY_DIR}/ctf"
REPORTS_DIR="${SECURITY_DIR}/reports"
SCRIPTS_DIR="${SECURITY_DIR}/scripts"
BIN_DIR="${HOME}/.local/bin"
ARCH="$(uname -m)"
[[ "${ARCH}" == "x86_64" ]] && GOARCH="amd64" || GOARCH="arm64"

# ---------------------------------------------------------------------------
# Helper: download latest GitHub release binary
# ---------------------------------------------------------------------------
gh_latest_download() {
  local repo="$1"      # e.g. "projectdiscovery/nuclei"
  local asset_pat="$2" # grep pattern for asset filename
  local dest="$3"      # destination path (full path)
  local desc="${4:-${repo}}"

  if [[ -f "${dest}" ]]; then
    log_skip "${desc} binary at ${dest}"
    return 0
  fi

  log_info "Downloading latest ${desc} from ${repo}…"
  local api_url="https://api.github.com/repos/${repo}/releases/latest"
  local download_url
  download_url=$(curl -fsSL "${api_url}" \
    | grep "browser_download_url" \
    | grep -i "${asset_pat}" \
    | head -1 \
    | cut -d'"' -f4)

  if [[ -z "${download_url}" ]]; then
    log_warn "Could not find release asset for ${desc} matching '${asset_pat}'. Skipping."
    return 0
  fi

  local tmpfile
  tmpfile=$(mktemp /tmp/gh-download-XXXXXX)
  curl -fsSL -o "${tmpfile}" "${download_url}"

  mkdir -p "$(dirname "${dest}")"

  if file "${tmpfile}" | grep -qi "zip"; then
    local tmpdir
    tmpdir=$(mktemp -d)
    unzip -q "${tmpfile}" -d "${tmpdir}"
    local bin_name
    bin_name=$(basename "${dest}")
    find "${tmpdir}" -type f -name "${bin_name}" -exec cp {} "${dest}" \;
    rm -rf "${tmpdir}"
  elif file "${tmpfile}" | grep -qi "gzip\|tar"; then
    local tmpdir
    tmpdir=$(mktemp -d)
    tar -xzf "${tmpfile}" -C "${tmpdir}"
    local bin_name
    bin_name=$(basename "${dest}")
    find "${tmpdir}" -type f -name "${bin_name}" -exec cp {} "${dest}" \;
    rm -rf "${tmpdir}"
  else
    cp "${tmpfile}" "${dest}"
  fi

  rm -f "${tmpfile}"
  chmod +x "${dest}"
  log_ok "${desc} installed to ${dest}"
}

# ---------------------------------------------------------------------------
# Helper: check if command exists
# ---------------------------------------------------------------------------
has_cmd() { command -v "$1" &>/dev/null; }

# ---------------------------------------------------------------------------
# 0. Directory Structure
# ---------------------------------------------------------------------------
log_section "Creating Security Directory Structure"

for dir in \
  "${SECURITY_DIR}" \
  "${TOOLS_DIR}" \
  "${WORDLISTS_DIR}" \
  "${CTF_DIR}" \
  "${REPORTS_DIR}" \
  "${SCRIPTS_DIR}" \
  "${BIN_DIR}"; do
  if [[ ! -d "${dir}" ]]; then
    mkdir -p "${dir}"
    log_ok "Created ${dir}"
  else
    log_skip "Directory ${dir}"
  fi
done

# Ensure ~/.local/bin is in PATH
if ! grep -q 'HOME/.local/bin' "${HOME}/.zshrc" 2>/dev/null && \
   ! grep -q 'HOME/.local/bin' "${HOME}/.bashrc" 2>/dev/null; then
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "${HOME}/.zshrc"
  log_ok "Added ~/.local/bin to PATH in .zshrc"
fi

# ---------------------------------------------------------------------------
# 1. APT: System Security Packages
# ---------------------------------------------------------------------------
log_section "Installing APT Security Packages"

sudo apt-get update -qq

APT_SECURITY_PACKAGES=(
  # Network Analysis
  nmap
  masscan
  netdiscover
  arp-scan
  tshark
  tcpdump
  netcat-openbsd
  socat
  proxychains4
  # Web Security
  nikto
  dirb
  whatweb
  curl
  httpie
  # Password / Hash
  john
  hashcat
  hydra
  medusa
  crunch
  # Forensics / Reverse
  binwalk
  foremost
  exiftool
  ltrace
  strace
  gdb
  # Wireless
  aircrack-ng
  kismet
  # Recon / OSINT
  whois
  dnsutils
  ncat
  # Build tools (needed for some installs)
  libssl-dev
  libffi-dev
  build-essential
  python3-dev
  python3-pip
  python3-venv
  git
  # Misc
  exploitdb
  seclists
  wordlists
)

MISSING_PKGS=()
for pkg in "${APT_SECURITY_PACKAGES[@]}"; do
  if ! dpkg -l "${pkg}" &>/dev/null 2>&1; then
    MISSING_PKGS+=("${pkg}")
  fi
done

if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
  log_info "Installing ${#MISSING_PKGS[@]} APT packages…"
  sudo apt-get install -y -qq \
    -o Dpkg::Options::="--force-confdef" \
    -o Dpkg::Options::="--force-confold" \
    "${MISSING_PKGS[@]}" || {
    log_warn "Some packages may have failed. Trying individually…"
    for pkg in "${MISSING_PKGS[@]}"; do
      sudo apt-get install -y -qq "${pkg}" 2>/dev/null || log_warn "Could not install ${pkg}"
    done
  }
  log_ok "APT security packages installed."
else
  log_skip "All APT security packages already installed"
fi

# Update nmap scripts
log_info "Updating nmap scripts database…"
sudo nmap --script-updatedb 2>/dev/null || log_warn "nmap script update failed (non-fatal)"

# ---------------------------------------------------------------------------
# 2. Termshark (TUI for tshark)
# ---------------------------------------------------------------------------
log_section "Termshark"

if ! has_cmd termshark; then
  gh_latest_download \
    "gcla/termshark" \
    "linux_${GOARCH}" \
    "${BIN_DIR}/termshark" \
    "termshark"
else
  log_skip "termshark"
fi

# ---------------------------------------------------------------------------
# 3. Web Security Binaries (GitHub releases)
# ---------------------------------------------------------------------------
log_section "Web Security Tools (Binaries)"

# gobuster
if ! has_cmd gobuster; then
  gh_latest_download \
    "OJ/gobuster" \
    "linux_amd64" \
    "${BIN_DIR}/gobuster" \
    "gobuster"
else
  log_skip "gobuster"
fi

# feroxbuster
if ! has_cmd feroxbuster; then
  gh_latest_download \
    "epi052/feroxbuster" \
    "x86_64-linux-feroxbuster.zip" \
    "${BIN_DIR}/feroxbuster" \
    "feroxbuster"
else
  log_skip "feroxbuster"
fi

# ffuf
if ! has_cmd ffuf; then
  gh_latest_download \
    "ffuf/ffuf" \
    "linux_amd64" \
    "${BIN_DIR}/ffuf" \
    "ffuf"
else
  log_skip "ffuf"
fi

# nuclei
if ! has_cmd nuclei; then
  gh_latest_download \
    "projectdiscovery/nuclei" \
    "linux_amd64" \
    "${BIN_DIR}/nuclei" \
    "nuclei"
  # update nuclei templates
  if has_cmd nuclei; then
    log_info "Updating nuclei templates…"
    nuclei -update-templates -silent 2>/dev/null || log_warn "nuclei template update failed (non-fatal)"
  fi
else
  log_skip "nuclei"
fi

# ---------------------------------------------------------------------------
# 4. ProjectDiscovery Tools (subfinder, dnsx, httpx)
# ---------------------------------------------------------------------------
log_section "ProjectDiscovery Recon Tools"

# subfinder
if ! has_cmd subfinder; then
  gh_latest_download \
    "projectdiscovery/subfinder" \
    "linux_amd64" \
    "${BIN_DIR}/subfinder" \
    "subfinder"
else
  log_skip "subfinder"
fi

# dnsx
if ! has_cmd dnsx; then
  gh_latest_download \
    "projectdiscovery/dnsx" \
    "linux_amd64" \
    "${BIN_DIR}/dnsx" \
    "dnsx"
else
  log_skip "dnsx"
fi

# httpx (projectdiscovery)
if ! has_cmd httpx; then
  gh_latest_download \
    "projectdiscovery/httpx" \
    "linux_amd64" \
    "${BIN_DIR}/httpx" \
    "httpx"
else
  log_skip "httpx"
fi

# amass
if ! has_cmd amass; then
  gh_latest_download \
    "owasp-amass/amass" \
    "linux_amd64" \
    "${BIN_DIR}/amass" \
    "amass"
else
  log_skip "amass"
fi

# ---------------------------------------------------------------------------
# 5. Python Security Tools (pip)
# ---------------------------------------------------------------------------
log_section "Python Security Libraries"

PYTHON_SEC_PKGS=(
  sqlmap
  wfuzz
  wafw00f
  theharvester
  sherlock-project
  scapy
  impacket
  pwntools
  paramiko
  cryptography
  pyOpenSSL
  requests-toolbelt
  volatility3
)

log_info "Installing Python security packages…"
for pkg in "${PYTHON_SEC_PKGS[@]}"; do
  if python3 -c "import ${pkg//-/_}" &>/dev/null 2>&1 || \
     python3 -c "import ${pkg%%[><=]*}" &>/dev/null 2>&1; then
    log_skip "Python package: ${pkg}"
  else
    pip3 install --quiet --user "${pkg}" 2>/dev/null || \
      log_warn "pip install ${pkg} failed — may require manual install"
  fi
done
log_ok "Python security packages processed."

# ---------------------------------------------------------------------------
# 6. sqlmap (ensure it's accessible as CLI)
# ---------------------------------------------------------------------------
log_section "sqlmap CLI"

if ! has_cmd sqlmap; then
  SQLMAP_DIR="${TOOLS_DIR}/sqlmap"
  if [[ ! -d "${SQLMAP_DIR}" ]]; then
    log_info "Cloning sqlmap…"
    git clone --quiet --depth 1 https://github.com/sqlmapproject/sqlmap.git "${SQLMAP_DIR}"
    ln -sf "${SQLMAP_DIR}/sqlmap.py" "${BIN_DIR}/sqlmap"
    chmod +x "${SQLMAP_DIR}/sqlmap.py"
    log_ok "sqlmap cloned and linked."
  else
    log_skip "sqlmap repo at ${SQLMAP_DIR}"
  fi
else
  log_skip "sqlmap"
fi

# ---------------------------------------------------------------------------
# 7. Metasploit Framework
# ---------------------------------------------------------------------------
log_section "Metasploit Framework"

if ! has_cmd msfconsole; then
  log_info "Installing Metasploit Framework…"
  # Use the official rapid7 installer
  if curl -fsSL "https://raw.githubusercontent.com/rapid7/metasploit-omnibus/master/config/templates/metasploit-framework-wrappers/msfupdate.erb" \
       -o /tmp/msfinstall 2>/dev/null; then
    chmod +x /tmp/msfinstall
    sudo /tmp/msfinstall 2>/dev/null || {
      log_warn "Rapid7 installer failed, trying apt…"
      sudo apt-get install -y -qq metasploit-framework 2>/dev/null || \
        log_warn "Metasploit apt install failed. Install manually: https://docs.metasploit.com/"
    }
    rm -f /tmp/msfinstall
  else
    log_warn "Could not download Metasploit installer. Try: sudo apt install metasploit-framework"
  fi
  has_cmd msfconsole && log_ok "Metasploit installed." || log_warn "Metasploit not found in PATH after install."
else
  log_skip "metasploit (msfconsole)"
fi

# ---------------------------------------------------------------------------
# 8. pwndbg / GDB enhancement
# ---------------------------------------------------------------------------
log_section "GDB + pwndbg"

PWNDBG_DIR="${TOOLS_DIR}/pwndbg"
if [[ ! -d "${PWNDBG_DIR}" ]]; then
  log_info "Cloning pwndbg…"
  git clone --quiet --depth 1 https://github.com/pwndbg/pwndbg.git "${PWNDBG_DIR}"
  cd "${PWNDBG_DIR}"
  ./setup.sh 2>/dev/null || log_warn "pwndbg setup failed — run ${PWNDBG_DIR}/setup.sh manually"
  cd - >/dev/null
  log_ok "pwndbg installed."
else
  log_skip "pwndbg at ${PWNDBG_DIR}"
fi

# ---------------------------------------------------------------------------
# 9. ropper (binary gadget finder)
# ---------------------------------------------------------------------------
log_section "ropper"

if ! has_cmd ropper; then
  pip3 install --quiet --user ropper 2>/dev/null || log_warn "ropper install failed"
  has_cmd ropper && log_ok "ropper installed." || log_warn "ropper not in PATH — check ~/.local/bin"
else
  log_skip "ropper"
fi

# ---------------------------------------------------------------------------
# 10. radare2
# ---------------------------------------------------------------------------
log_section "radare2"

if ! has_cmd r2; then
  log_info "Installing radare2 via installer script…"
  if curl -fsSL https://raw.githubusercontent.com/radareorg/radare2/master/sys/install.sh \
       -o /tmp/r2install.sh 2>/dev/null; then
    chmod +x /tmp/r2install.sh
    sudo bash /tmp/r2install.sh 2>/dev/null || {
      log_warn "r2 installer failed. Trying apt…"
      sudo apt-get install -y -qq radare2 2>/dev/null || log_warn "radare2 apt install failed"
    }
    rm -f /tmp/r2install.sh
  else
    sudo apt-get install -y -qq radare2 2>/dev/null || log_warn "radare2 install failed"
  fi
  has_cmd r2 && log_ok "radare2 installed." || log_warn "r2 not found in PATH"
else
  log_skip "radare2 (r2)"
fi

# ---------------------------------------------------------------------------
# 11. Ghidra Setup Script
# ---------------------------------------------------------------------------
log_section "Ghidra Setup Script"

GHIDRA_SETUP="${TOOLS_DIR}/install-ghidra.sh"
if [[ ! -f "${GHIDRA_SETUP}" ]]; then
  log_info "Creating Ghidra installer script at ${GHIDRA_SETUP}…"
  cat > "${GHIDRA_SETUP}" << 'GHIDRA_EOF'
#!/usr/bin/env bash
# install-ghidra.sh — Download and set up Ghidra
set -euo pipefail

INSTALL_DIR="${HOME}/security/tools/ghidra"
BIN_DIR="${HOME}/.local/bin"

echo "🔍 Checking Java…"
if ! command -v java &>/dev/null; then
  echo "⚠️  Java not found. Installing OpenJDK 17…"
  sudo apt-get install -y -qq openjdk-17-jdk
fi

JAVA_VER=$(java -version 2>&1 | awk -F '"' '/version/ {print $2}' | cut -d'.' -f1)
if [[ "${JAVA_VER}" -lt 17 ]]; then
  echo "⚠️  Java 17+ required. Installing openjdk-17-jdk…"
  sudo apt-get install -y -qq openjdk-17-jdk
fi
echo "✅ Java: $(java -version 2>&1 | head -1)"

echo "🌐 Fetching latest Ghidra release…"
API_URL="https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest"
DOWNLOAD_URL=$(curl -fsSL "${API_URL}" \
  | grep browser_download_url \
  | grep '\.zip' \
  | head -1 \
  | cut -d'"' -f4)

if [[ -z "${DOWNLOAD_URL}" ]]; then
  echo "❌ Could not find Ghidra download URL. Visit: https://ghidra-sre.org/"
  exit 1
fi

echo "⬇️  Downloading Ghidra from ${DOWNLOAD_URL}…"
mkdir -p "${INSTALL_DIR}"
TMP=$(mktemp /tmp/ghidra-XXXXXX.zip)
curl -fsSL -o "${TMP}" "${DOWNLOAD_URL}"

echo "📦 Extracting Ghidra…"
unzip -q "${TMP}" -d "${INSTALL_DIR}"
rm -f "${TMP}"

GHIDRA_HOME=$(find "${INSTALL_DIR}" -maxdepth 1 -type d -name 'ghidra_*' | head -1)
echo "📁 Ghidra home: ${GHIDRA_HOME}"

# Create launcher
cat > "${BIN_DIR}/ghidra" << EOF
#!/usr/bin/env bash
exec "${GHIDRA_HOME}/ghidraRun" "\$@"
EOF
chmod +x "${BIN_DIR}/ghidra"

echo ""
echo "✅ Ghidra installed!"
echo "   Launch: ghidra"
echo "   Home:   ${GHIDRA_HOME}"
GHIDRA_EOF
  chmod +x "${GHIDRA_SETUP}"
  log_ok "Ghidra setup script created at ${GHIDRA_SETUP}"
  log_info "Run '${GHIDRA_SETUP}' to install Ghidra (requires internet + ~1GB disk)."
else
  log_skip "Ghidra setup script"
fi

# ---------------------------------------------------------------------------
# 12. John the Ripper (Jumbo)
# ---------------------------------------------------------------------------
log_section "John the Ripper (Jumbo)"

if ! has_cmd john; then
  log_warn "John the Ripper not found. Trying apt (standard)…"
  sudo apt-get install -y -qq john 2>/dev/null || log_warn "john apt install failed"
  has_cmd john && log_ok "John installed." || {
    log_warn "To build Jumbo: https://github.com/openwall/john"
    log_info "Quick build:"
    log_info "  git clone --depth=1 https://github.com/openwall/john ~/security/tools/john-jumbo"
    log_info "  cd ~/security/tools/john-jumbo/src && ./configure && make -j\$(nproc)"
  }
else
  log_skip "john"
fi

# ---------------------------------------------------------------------------
# 13. Wordlists (rockyou.txt)
# ---------------------------------------------------------------------------
log_section "Wordlists"

ROCKYOU_DEST="${WORDLISTS_DIR}/rockyou.txt"
ROCKYOU_GZ="${ROCKYOU_DEST}.gz"

if [[ -f "${ROCKYOU_DEST}" ]]; then
  log_skip "rockyou.txt ($(wc -l < "${ROCKYOU_DEST}") lines)"
else
  # Check if system seclists package installed it
  SYSTEM_ROCKYOU=""
  for candidate in \
    /usr/share/wordlists/rockyou.txt \
    /usr/share/wordlists/rockyou.txt.gz \
    /usr/share/seclists/Passwords/Leaked-Databases/rockyou.txt; do
    if [[ -f "${candidate}" ]]; then
      SYSTEM_ROCKYOU="${candidate}"
      break
    fi
  done

  if [[ -n "${SYSTEM_ROCKYOU}" ]]; then
    log_info "Found system rockyou at ${SYSTEM_ROCKYOU}, linking…"
    if [[ "${SYSTEM_ROCKYOU}" == *.gz ]]; then
      gzip -d -k "${SYSTEM_ROCKYOU}" -c > "${ROCKYOU_DEST}"
    else
      ln -sf "${SYSTEM_ROCKYOU}" "${ROCKYOU_DEST}"
    fi
    log_ok "rockyou.txt available at ${ROCKYOU_DEST}"
  else
    log_info "Downloading rockyou.txt from GitHub…"
    # Download from SecLists GitHub
    ROCKYOU_URL="https://github.com/danielmiessler/SecLists/raw/master/Passwords/Leaked-Databases/rockyou.txt.tar.gz"
    if curl -fsSL -o "${ROCKYOU_GZ}" "${ROCKYOU_URL}" 2>/dev/null; then
      tar -xzf "${ROCKYOU_GZ}" -C "${WORDLISTS_DIR}" 2>/dev/null || \
        gzip -d "${ROCKYOU_GZ}" 2>/dev/null || true
      rm -f "${ROCKYOU_GZ}"
      [[ -f "${ROCKYOU_DEST}" ]] && log_ok "rockyou.txt downloaded." || \
        log_warn "rockyou.txt extraction may have used different filename in ${WORDLISTS_DIR}"
    else
      log_warn "Could not download rockyou.txt automatically."
      log_info "Manual download: curl -L https://github.com/danielmiessler/SecLists/raw/master/Passwords/Leaked-Databases/rockyou.txt.tar.gz -o ${WORDLISTS_DIR}/rockyou.txt.tar.gz"
    fi
  fi
fi

# SecLists symlink
if [[ -d /usr/share/seclists ]] && [[ ! -L "${WORDLISTS_DIR}/seclists" ]]; then
  ln -sf /usr/share/seclists "${WORDLISTS_DIR}/seclists"
  log_ok "Symlinked /usr/share/seclists → ${WORDLISTS_DIR}/seclists"
fi

# ---------------------------------------------------------------------------
# 14. theHarvester (ensure git version)
# ---------------------------------------------------------------------------
log_section "theHarvester"

HARVESTER_DIR="${TOOLS_DIR}/theHarvester"
if ! has_cmd theHarvester && [[ ! -d "${HARVESTER_DIR}" ]]; then
  log_info "Cloning theHarvester…"
  git clone --quiet --depth 1 https://github.com/laramies/theHarvester.git "${HARVESTER_DIR}"
  pip3 install --quiet --user -r "${HARVESTER_DIR}/requirements/base.txt" 2>/dev/null || true
  ln -sf "${HARVESTER_DIR}/theHarvester.py" "${BIN_DIR}/theHarvester"
  chmod +x "${HARVESTER_DIR}/theHarvester.py"
  log_ok "theHarvester installed at ${HARVESTER_DIR}"
else
  log_skip "theHarvester"
fi

# ---------------------------------------------------------------------------
# 15. Volatility3
# ---------------------------------------------------------------------------
log_section "Volatility3"

VOL3_DIR="${TOOLS_DIR}/volatility3"
if ! has_cmd vol3 && [[ ! -d "${VOL3_DIR}" ]]; then
  log_info "Cloning volatility3…"
  git clone --quiet --depth 1 https://github.com/volatilityfoundation/volatility3.git "${VOL3_DIR}"
  pip3 install --quiet --user -e "${VOL3_DIR}" 2>/dev/null || {
    pip3 install --quiet --user volatility3 2>/dev/null || \
      log_warn "volatility3 pip install failed"
  }
  log_ok "volatility3 installed."
else
  log_skip "volatility3"
fi

# ---------------------------------------------------------------------------
# 16. Helper Scripts
# ---------------------------------------------------------------------------
log_section "Writing Helper Scripts"

# --- scan-quick.sh ---
cat > "${SCRIPTS_DIR}/scan-quick.sh" << 'SCAN_EOF'
#!/usr/bin/env bash
# scan-quick.sh — Quick nmap scan on a target
# Usage: ./scan-quick.sh <target> [output-name]
# Example: ./scan-quick.sh 192.168.1.0/24 home-network

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; BOLD='\033[1m'; RESET='\033[0m'

TARGET="${1:-}"
OUTPUT_NAME="${2:-scan-$(date +%Y%m%d-%H%M%S)}"
REPORTS_DIR="${HOME}/security/reports"

if [[ -z "${TARGET}" ]]; then
  echo -e "${RED}Usage: $0 <target> [output-name]${RESET}"
  echo "  target: IP, CIDR, or hostname"
  exit 1
fi

mkdir -p "${REPORTS_DIR}"
OUTPUT="${REPORTS_DIR}/${OUTPUT_NAME}"

echo -e "${BOLD}${BLUE}🔍 Quick nmap scan: ${TARGET}${RESET}"
echo -e "${YELLOW}📁 Output: ${OUTPUT}.*${RESET}"
echo ""

echo -e "${BLUE}[1/3]${RESET} Quick TCP port discovery…"
sudo nmap -sS -T4 --open -p- \
  -oN "${OUTPUT}-full-tcp.txt" \
  -oX "${OUTPUT}-full-tcp.xml" \
  "${TARGET}" | tee "${OUTPUT}-full-tcp-live.txt"

# Extract open ports for targeted scan
PORTS=$(grep '^[0-9]' "${OUTPUT}-full-tcp.txt" | grep open | awk '{print $1}' | cut -d'/' -f1 | tr '\n' ',' | sed 's/,$//')

if [[ -n "${PORTS}" ]]; then
  echo ""
  echo -e "${BLUE}[2/3]${RESET} Service/version detection on open ports: ${PORTS}…"
  sudo nmap -sV -sC -A -p "${PORTS}" \
    -oN "${OUTPUT}-services.txt" \
    -oX "${OUTPUT}-services.xml" \
    "${TARGET}" | tee "${OUTPUT}-services-live.txt"

  echo ""
  echo -e "${BLUE}[3/3]${RESET} UDP scan (top 100)…"
  sudo nmap -sU --top-ports 100 -T3 \
    -oN "${OUTPUT}-udp.txt" \
    "${TARGET}" 2>/dev/null | tee "${OUTPUT}-udp-live.txt"
else
  echo -e "${YELLOW}⚠️  No open TCP ports found.${RESET}"
fi

echo ""
echo -e "${GREEN}✅ Scan complete! Reports saved to ${REPORTS_DIR}/${OUTPUT_NAME}.*${RESET}"
SCAN_EOF
chmod +x "${SCRIPTS_DIR}/scan-quick.sh"
log_ok "Created scan-quick.sh"

# --- enum-web.sh ---
cat > "${SCRIPTS_DIR}/enum-web.sh" << 'WEB_EOF'
#!/usr/bin/env bash
# enum-web.sh — Web enumeration: nikto + gobuster + whatweb
# Usage: ./enum-web.sh <url> [wordlist]
# Example: ./enum-web.sh http://192.168.1.100

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; BOLD='\033[1m'; RESET='\033[0m'

TARGET_URL="${1:-}"
WORDLIST="${2:-}"
REPORTS_DIR="${HOME}/security/reports"
WORDLISTS_DIR="${HOME}/security/wordlists"
OUTPUT_NAME="web-enum-$(echo "${TARGET_URL}" | tr '/:.' '-')-$(date +%Y%m%d-%H%M%S)"
OUTPUT_DIR="${REPORTS_DIR}/${OUTPUT_NAME}"

if [[ -z "${TARGET_URL}" ]]; then
  echo -e "${RED}Usage: $0 <url> [wordlist]${RESET}"
  echo "  url:      e.g. http://192.168.1.100 or https://target.com"
  exit 1
fi

# Auto-select wordlist
if [[ -z "${WORDLIST}" ]]; then
  for wl in \
    "${WORDLISTS_DIR}/seclists/Discovery/Web-Content/directory-list-2.3-medium.txt" \
    "${WORDLISTS_DIR}/seclists/Discovery/Web-Content/common.txt" \
    /usr/share/dirb/wordlists/common.txt \
    /usr/share/wordlists/dirb/common.txt; do
    if [[ -f "${wl}" ]]; then
      WORDLIST="${wl}"
      break
    fi
  done
fi

if [[ -z "${WORDLIST}" ]]; then
  echo -e "${YELLOW}⚠️  No wordlist found. Using minimal built-in list.${RESET}"
  WORDLIST="${WORDLISTS_DIR}/common-mini.txt"
  printf '%s\n' admin login backup config test api v1 v2 static assets uploads files docs \
    .htaccess .git robots.txt sitemap.xml wp-admin wp-login.php > "${WORDLIST}"
fi

mkdir -p "${OUTPUT_DIR}"

echo -e "${BOLD}${BLUE}🌐 Web Enumeration: ${TARGET_URL}${RESET}"
echo -e "${YELLOW}📁 Output: ${OUTPUT_DIR}/${RESET}"
echo -e "${YELLOW}📖 Wordlist: ${WORDLIST}${RESET}"
echo ""

# WhatWeb
echo -e "${BLUE}[1/3]${RESET} 🔎 WhatWeb fingerprinting…"
if command -v whatweb &>/dev/null; then
  whatweb -a 3 "${TARGET_URL}" 2>/dev/null | tee "${OUTPUT_DIR}/whatweb.txt" || \
    echo "WhatWeb failed" | tee "${OUTPUT_DIR}/whatweb.txt"
  echo -e "${GREEN}✅ WhatWeb done${RESET}"
else
  echo -e "${YELLOW}⚠️  whatweb not found${RESET}"
fi

echo ""

# Nikto
echo -e "${BLUE}[2/3]${RESET} 🔍 Nikto vulnerability scan…"
if command -v nikto &>/dev/null; then
  nikto -h "${TARGET_URL}" -output "${OUTPUT_DIR}/nikto.txt" -Format txt 2>/dev/null || \
    nikto -h "${TARGET_URL}" 2>/dev/null | tee "${OUTPUT_DIR}/nikto.txt" || \
    echo "Nikto failed" | tee "${OUTPUT_DIR}/nikto.txt"
  echo -e "${GREEN}✅ Nikto done${RESET}"
else
  echo -e "${YELLOW}⚠️  nikto not found${RESET}"
fi

echo ""

# Gobuster
echo -e "${BLUE}[3/3]${RESET} 💥 Gobuster directory brute force…"
if command -v gobuster &>/dev/null; then
  gobuster dir \
    -u "${TARGET_URL}" \
    -w "${WORDLIST}" \
    -t 40 \
    --no-error \
    -o "${OUTPUT_DIR}/gobuster.txt" \
    -x php,html,txt,js,json,xml,bak,old 2>/dev/null || \
    echo "Gobuster failed" | tee "${OUTPUT_DIR}/gobuster.txt"
  echo -e "${GREEN}✅ Gobuster done${RESET}"
else
  echo -e "${YELLOW}⚠️  gobuster not found${RESET}"
fi

echo ""
echo -e "${GREEN}✅ Web enumeration complete! Results: ${OUTPUT_DIR}/${RESET}"
ls -lh "${OUTPUT_DIR}/"
WEB_EOF
chmod +x "${SCRIPTS_DIR}/enum-web.sh"
log_ok "Created enum-web.sh"

# --- recon.sh ---
cat > "${SCRIPTS_DIR}/recon.sh" << 'RECON_EOF'
#!/usr/bin/env bash
# recon.sh — Full domain recon: subfinder + amass + theHarvester
# Usage: ./recon.sh <domain>
# Example: ./recon.sh example.com

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; BOLD='\033[1m'; RESET='\033[0m'

DOMAIN="${1:-}"
REPORTS_DIR="${HOME}/security/reports"
OUTPUT_DIR="${REPORTS_DIR}/recon-${DOMAIN}-$(date +%Y%m%d-%H%M%S)"
BIN_DIR="${HOME}/.local/bin"
export PATH="${BIN_DIR}:${PATH}"

if [[ -z "${DOMAIN}" ]]; then
  echo -e "${RED}Usage: $0 <domain>${RESET}"
  exit 1
fi

mkdir -p "${OUTPUT_DIR}"
MERGED="${OUTPUT_DIR}/all-subdomains.txt"

echo -e "${BOLD}${BLUE}🕵️  Full Recon: ${DOMAIN}${RESET}"
echo -e "${YELLOW}📁 Output: ${OUTPUT_DIR}/${RESET}"
echo ""

# Subfinder
echo -e "${BLUE}[1/4]${RESET} 🔍 subfinder passive DNS…"
if command -v subfinder &>/dev/null; then
  subfinder -d "${DOMAIN}" -silent -o "${OUTPUT_DIR}/subfinder.txt" 2>/dev/null && \
    echo -e "${GREEN}✅ subfinder: $(wc -l < "${OUTPUT_DIR}/subfinder.txt") subdomains${RESET}" || \
    echo -e "${YELLOW}⚠️  subfinder failed${RESET}"
else
  echo -e "${YELLOW}⚠️  subfinder not found${RESET}"
fi

# Amass
echo ""
echo -e "${BLUE}[2/4]${RESET} 🌐 amass passive enum (may take a while)…"
if command -v amass &>/dev/null; then
  timeout 300 amass enum -passive -d "${DOMAIN}" \
    -o "${OUTPUT_DIR}/amass.txt" 2>/dev/null && \
    echo -e "${GREEN}✅ amass: $(wc -l < "${OUTPUT_DIR}/amass.txt") subdomains${RESET}" || \
    echo -e "${YELLOW}⚠️  amass failed or timed out${RESET}"
else
  echo -e "${YELLOW}⚠️  amass not found${RESET}"
fi

# theHarvester
echo ""
echo -e "${BLUE}[3/4]${RESET} 🌾 theHarvester OSINT gathering…"
HARVESTER_CMD=""
command -v theHarvester &>/dev/null && HARVESTER_CMD="theHarvester"
command -v theHarvester.py &>/dev/null && HARVESTER_CMD="theHarvester.py"
[[ -f "${HOME}/security/tools/theHarvester/theHarvester.py" ]] && \
  HARVESTER_CMD="python3 ${HOME}/security/tools/theHarvester/theHarvester.py"

if [[ -n "${HARVESTER_CMD}" ]]; then
  ${HARVESTER_CMD} -d "${DOMAIN}" -b all \
    -f "${OUTPUT_DIR}/harvester" 2>/dev/null && \
    echo -e "${GREEN}✅ theHarvester done${RESET}" || \
    echo -e "${YELLOW}⚠️  theHarvester failed${RESET}"
else
  echo -e "${YELLOW}⚠️  theHarvester not found${RESET}"
fi

# DNS resolution with dnsx
echo ""
echo -e "${BLUE}[4/4]${RESET} 🔓 Resolving discovered subdomains with dnsx…"

# Merge all subdomains
cat "${OUTPUT_DIR}/subfinder.txt" "${OUTPUT_DIR}/amass.txt" 2>/dev/null | \
  sort -u > "${MERGED}"
TOTAL=$(wc -l < "${MERGED}")
echo -e "${YELLOW}📊 Total unique subdomains: ${TOTAL}${RESET}"

if command -v dnsx &>/dev/null && [[ "${TOTAL}" -gt 0 ]]; then
  dnsx -l "${MERGED}" -silent -resp \
    -o "${OUTPUT_DIR}/resolved.txt" 2>/dev/null && \
    echo -e "${GREEN}✅ Resolved: $(wc -l < "${OUTPUT_DIR}/resolved.txt") live hosts${RESET}" || \
    echo -e "${YELLOW}⚠️  dnsx failed${RESET}"
fi

# WHOIS
echo ""
echo -e "${BLUE}[+]${RESET} 📋 WHOIS lookup…"
whois "${DOMAIN}" > "${OUTPUT_DIR}/whois.txt" 2>/dev/null && \
  echo -e "${GREEN}✅ WHOIS saved${RESET}" || true

echo ""
echo -e "${GREEN}✅ Recon complete!${RESET}"
echo -e "📁 Results directory: ${OUTPUT_DIR}"
ls -lh "${OUTPUT_DIR}/"
RECON_EOF
chmod +x "${SCRIPTS_DIR}/recon.sh"
log_ok "Created recon.sh"

# ---------------------------------------------------------------------------
# 17. Shell Aliases
# ---------------------------------------------------------------------------
log_section "Security Aliases"

ALIAS_BLOCK='
# ── Security Tools Aliases ──────────────────────────────────────────────────
export PATH="$HOME/.local/bin:$PATH"
alias sec="cd ~/security"
alias ctf="cd ~/security/ctf"
alias wordlists="ls ~/security/wordlists/"
alias scan="~/security/scripts/scan-quick.sh"
alias enum-web="~/security/scripts/enum-web.sh"
alias recon="~/security/scripts/recon.sh"
alias msfdb-init="sudo msfdb init && msfconsole"
alias sqlmap="sqlmap --batch"
# ProjectDiscovery shortcuts
alias pd-nuclei="nuclei -update-templates && nuclei"
'

RC_FILE="${HOME}/.zshrc"
[[ ! -f "${RC_FILE}" ]] && RC_FILE="${HOME}/.bashrc"

if ! grep -q "Security Tools Aliases" "${RC_FILE}" 2>/dev/null; then
  echo "${ALIAS_BLOCK}" >> "${RC_FILE}"
  log_ok "Security aliases added to ${RC_FILE}"
else
  log_skip "Security aliases (already in ${RC_FILE})"
fi

# ---------------------------------------------------------------------------
# 18. Completion Summary
# ---------------------------------------------------------------------------
log_section "Security Tools Setup Complete"

print_status() {
  local tool="$1"
  local cmd="${2:-$1}"
  if has_cmd "${cmd}"; then
    echo -e "  ${GREEN}✅${RESET}  ${tool}"
  else
    echo -e "  ${YELLOW}⚠️ ${RESET}  ${tool} (not in PATH)"
  fi
}

echo -e "${BOLD}Network Analysis:${RESET}"
print_status "nmap" "nmap"
print_status "masscan" "masscan"
print_status "tshark" "tshark"
print_status "tcpdump" "tcpdump"
print_status "termshark" "termshark"
print_status "netcat" "nc"
print_status "socat" "socat"

echo ""
echo -e "${BOLD}Web Security:${RESET}"
print_status "nikto" "nikto"
print_status "dirb" "dirb"
print_status "gobuster" "gobuster"
print_status "feroxbuster" "feroxbuster"
print_status "ffuf" "ffuf"
print_status "nuclei" "nuclei"
print_status "whatweb" "whatweb"
print_status "sqlmap" "sqlmap"
print_status "wfuzz" "wfuzz"

echo ""
echo -e "${BOLD}Password / Hash:${RESET}"
print_status "john" "john"
print_status "hashcat" "hashcat"
print_status "hydra" "hydra"
print_status "medusa" "medusa"
print_status "crunch" "crunch"

echo ""
echo -e "${BOLD}Exploitation:${RESET}"
print_status "metasploit" "msfconsole"
print_status "pwntools (python)" "python3 -c import pwn"

echo ""
echo -e "${BOLD}Recon / OSINT:${RESET}"
print_status "subfinder" "subfinder"
print_status "amass" "amass"
print_status "dnsx" "dnsx"
print_status "httpx" "httpx"
print_status "nuclei" "nuclei"

echo ""
echo -e "${BOLD}Forensics / Reverse:${RESET}"
print_status "binwalk" "binwalk"
print_status "foremost" "foremost"
print_status "exiftool" "exiftool"
print_status "radare2" "r2"
print_status "gdb" "gdb"
print_status "ltrace" "ltrace"
print_status "strace" "strace"

echo ""
echo -e "${BOLD}Directory structure:${RESET}"
echo -e "  ${CYAN}${SECURITY_DIR}/${RESET}"
echo -e "  ├── wordlists/   $(ls "${WORDLISTS_DIR}" 2>/dev/null | wc -l) item(s)"
echo -e "  ├── tools/       $(ls "${TOOLS_DIR}" 2>/dev/null | wc -l) item(s)"
echo -e "  ├── ctf/"
echo -e "  ├── reports/"
echo -e "  └── scripts/     scan-quick.sh  enum-web.sh  recon.sh"
echo ""
echo -e "${YELLOW}⚠️  LEGAL NOTICE: Use these tools only on systems you own or have explicit${RESET}"
echo -e "${YELLOW}   written permission to test. Unauthorized use is illegal.${RESET}"
echo ""
echo -e "${GREEN}${BOLD}✅ Security tools setup complete! Reload shell: source ${RC_FILE}${RESET}"
