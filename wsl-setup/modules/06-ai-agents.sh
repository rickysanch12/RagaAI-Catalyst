#!/usr/bin/env bash
# =============================================================================
# 06-ai-agents.sh — AI tools, agents, and research environment setup for WSL2
# Installs CLI AI tools, Ollama, Python AI research stack, agent frameworks,
# JupyterLab, and configures API key management.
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
  echo -e "${BOLD}${CYAN}  🤖 $*${RESET}"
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

AI_DIR="${HOME}/ai"
RESEARCH_ENV="${AI_DIR}/research-env"
FRAMEWORKS_DIR="${AI_DIR}/frameworks"
NOTEBOOKS_DIR="${AI_DIR}/notebooks"
SCRIPTS_DIR="${HOME}/scripts"
CONFIG_DIR="${HOME}/.config"
BIN_DIR="${HOME}/.local/bin"

# ---------------------------------------------------------------------------
# Helper: check if command exists
# ---------------------------------------------------------------------------
has_cmd() { command -v "$1" &>/dev/null; }

# ---------------------------------------------------------------------------
# Helper: pip install inside the research venv
# ---------------------------------------------------------------------------
venv_pip() {
  "${RESEARCH_ENV}/bin/pip" install --quiet "$@"
}

# ---------------------------------------------------------------------------
# 0. Directory Structure
# ---------------------------------------------------------------------------
log_section "Creating AI Directory Structure"

for dir in \
  "${AI_DIR}" \
  "${FRAMEWORKS_DIR}" \
  "${NOTEBOOKS_DIR}" \
  "${SCRIPTS_DIR}" \
  "${CONFIG_DIR}" \
  "${BIN_DIR}"; do
  if [[ ! -d "${dir}" ]]; then
    mkdir -p "${dir}"
    log_ok "Created ${dir}"
  else
    log_skip "Directory ${dir}"
  fi
done

# ---------------------------------------------------------------------------
# 1. Node.js AI CLI Tools
# ---------------------------------------------------------------------------
log_section "Node.js AI CLI Tools"

# Ensure Node / npm available
if ! has_cmd npm; then
  log_warn "npm not found. Installing Node.js LTS via NodeSource…"
  curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash - 2>/dev/null
  sudo apt-get install -y -qq nodejs
fi
log_ok "Node: $(node --version 2>/dev/null || echo 'unknown')  npm: $(npm --version 2>/dev/null || echo 'unknown')"

# Claude Code
if ! has_cmd claude; then
  log_info "Installing Claude Code (@anthropic-ai/claude-code)…"
  npm install -g @anthropic-ai/claude-code --silent 2>/dev/null || \
    log_warn "Claude Code install failed. Try: npm install -g @anthropic-ai/claude-code"
  has_cmd claude && log_ok "Claude Code installed." || log_warn "claude not in PATH"
else
  log_skip "Claude Code (claude)"
fi

# OpenAI Codex CLI
if ! npm list -g @openai/codex &>/dev/null 2>&1; then
  log_info "Installing OpenAI Codex CLI…"
  npm install -g @openai/codex --silent 2>/dev/null || \
    log_warn "OpenAI Codex CLI install failed."
  log_ok "OpenAI Codex CLI installed."
else
  log_skip "OpenAI Codex CLI"
fi

# ---------------------------------------------------------------------------
# 2. Python AI CLI Tools (user-level pip)
# ---------------------------------------------------------------------------
log_section "Python AI CLI Tools"

# Ensure python3-pip and venv
sudo apt-get install -y -qq python3-pip python3-venv python3-dev 2>/dev/null || true

install_pip_tool() {
  local pkg="$1"
  local check_cmd="${2:-${pkg}}"
  if has_cmd "${check_cmd}"; then
    log_skip "${pkg}"
  else
    log_info "Installing ${pkg}…"
    pip3 install --quiet --user "${pkg}" 2>/dev/null || \
      log_warn "pip install ${pkg} failed"
    has_cmd "${check_cmd}" && log_ok "${pkg} installed." || \
      log_warn "${check_cmd} not in PATH after install (check ~/.local/bin)"
  fi
}

# Aider
install_pip_tool "aider-chat" "aider"

# LLM CLI
install_pip_tool "llm" "llm"

# LLM plugins
if has_cmd llm; then
  for plugin in llm-anthropic llm-openai; do
    if ! llm plugins 2>/dev/null | grep -q "${plugin}"; then
      log_info "Installing LLM plugin: ${plugin}…"
      llm install "${plugin}" 2>/dev/null || log_warn "llm install ${plugin} failed"
    else
      log_skip "LLM plugin: ${plugin}"
    fi
  done
fi

# ---------------------------------------------------------------------------
# 3. Ollama
# ---------------------------------------------------------------------------
log_section "Ollama (Local LLM Server)"

if ! has_cmd ollama; then
  log_info "Installing Ollama…"
  curl -fsSL https://ollama.ai/install.sh | sh 2>/dev/null || {
    log_warn "Ollama installer failed. Trying manual download…"
    local_arch="$(uname -m)"
    [[ "${local_arch}" == "x86_64" ]] && OLLAMA_ARCH="amd64" || OLLAMA_ARCH="arm64"
    curl -fsSL \
      "https://github.com/ollama/ollama/releases/latest/download/ollama-linux-${OLLAMA_ARCH}" \
      -o "${BIN_DIR}/ollama" 2>/dev/null && chmod +x "${BIN_DIR}/ollama" || \
      log_warn "Ollama manual download also failed."
  }
  has_cmd ollama && log_ok "Ollama installed: $(ollama --version 2>/dev/null)" || \
    log_warn "ollama not in PATH"
else
  log_skip "Ollama ($(ollama --version 2>/dev/null))"
fi

# Ollama model pull script
OLLAMA_MODELS_SCRIPT="${AI_DIR}/ollama-models.sh"
if [[ ! -f "${OLLAMA_MODELS_SCRIPT}" ]]; then
  log_info "Creating ollama-models.sh…"
  cat > "${OLLAMA_MODELS_SCRIPT}" << 'OLLAMA_MODELS_EOF'
#!/usr/bin/env bash
# ollama-models.sh — Pull recommended Ollama models
# Usage: ./ollama-models.sh [model1 model2 ...]
# Without args: pull all default models

set -euo pipefail

BOLD='\033[1m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; RESET='\033[0m'

DEFAULT_MODELS=(
  "codellama:7b"       # Code generation
  "mistral:7b"         # General purpose, fast
  "llama3:8b"          # Meta's flagship small model
  "phi3:mini"          # Microsoft Phi-3, very small/fast
  "nomic-embed-text"   # Text embeddings (for RAG)
)

MODELS=("${@:-${DEFAULT_MODELS[@]}}")

# Start Ollama if not running
if ! pgrep -x ollama &>/dev/null; then
  echo -e "${YELLOW}⚠️  Ollama not running. Starting…${RESET}"
  ollama serve &>/dev/null &
  sleep 3
fi

echo -e "${BOLD}${BLUE}🦙 Pulling Ollama models…${RESET}"
echo ""

for model in "${MODELS[@]}"; do
  echo -e "${BLUE}[PULL]${RESET} ${model}…"
  ollama pull "${model}" && \
    echo -e "${GREEN}✅ ${model} ready${RESET}" || \
    echo -e "${YELLOW}⚠️  ${model} failed${RESET}"
  echo ""
done

echo -e "${GREEN}✅ Done! Installed models:${RESET}"
ollama list
OLLAMA_MODELS_EOF
  chmod +x "${OLLAMA_MODELS_SCRIPT}"
  log_ok "Created ollama-models.sh"
else
  log_skip "ollama-models.sh"
fi

# Systemd user service for Ollama
OLLAMA_SERVICE_DIR="${HOME}/.config/systemd/user"
OLLAMA_SERVICE="${OLLAMA_SERVICE_DIR}/ollama.service"
mkdir -p "${OLLAMA_SERVICE_DIR}"
if [[ ! -f "${OLLAMA_SERVICE}" ]]; then
  log_info "Creating Ollama systemd user service…"
  cat > "${OLLAMA_SERVICE}" << 'OLLAMA_SVC_EOF'
[Unit]
Description=Ollama Local LLM Server
After=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/bin/ollama serve
Restart=on-failure
RestartSec=5
Environment=OLLAMA_HOST=0.0.0.0:11434

[Install]
WantedBy=default.target
OLLAMA_SVC_EOF
  # Try to enable (only works if systemd user is available)
  systemctl --user enable ollama.service 2>/dev/null || \
    log_warn "systemctl --user not available (WSL2 without systemd). Use 'ollama-start' alias."
  log_ok "Ollama service file created at ${OLLAMA_SERVICE}"
else
  log_skip "Ollama systemd service"
fi

# ---------------------------------------------------------------------------
# 4. Python Research Virtual Environment
# ---------------------------------------------------------------------------
log_section "Python AI Research Virtual Environment"

if [[ ! -d "${RESEARCH_ENV}" ]]; then
  log_info "Creating research venv at ${RESEARCH_ENV}…"
  python3 -m venv "${RESEARCH_ENV}"
  log_ok "Research venv created."
else
  log_skip "Research venv at ${RESEARCH_ENV}"
fi

# Upgrade pip inside venv
log_info "Upgrading pip in research venv…"
"${RESEARCH_ENV}/bin/pip" install --quiet --upgrade pip setuptools wheel

# Install all packages in logical groups
log_info "Installing PyTorch (CPU) + core ML…"
venv_pip torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cpu 2>/dev/null || {
  log_warn "PyTorch CPU install with special index failed. Trying standard install…"
  venv_pip torch torchvision torchaudio 2>/dev/null || log_warn "PyTorch install failed"
}

log_info "Installing HuggingFace stack…"
venv_pip \
  transformers \
  datasets \
  tokenizers \
  accelerate \
  huggingface_hub \
  evaluate \
  sentence-transformers \
  2>/dev/null || log_warn "Some HuggingFace packages failed"

log_info "Installing LangChain stack…"
venv_pip \
  langchain \
  langchain-community \
  langchain-anthropic \
  langchain-openai \
  2>/dev/null || log_warn "Some LangChain packages failed"

log_info "Installing AI provider SDKs…"
venv_pip openai anthropic 2>/dev/null || log_warn "AI SDK install failed"

log_info "Installing vector stores + RAG…"
venv_pip \
  chromadb \
  faiss-cpu \
  2>/dev/null || log_warn "Vector store install failed"

log_info "Installing Jupyter + data science…"
venv_pip \
  jupyter \
  jupyterlab \
  ipywidgets \
  pandas \
  numpy \
  scipy \
  matplotlib \
  seaborn \
  plotly \
  2>/dev/null || log_warn "Jupyter/data science install failed"

log_info "Installing agent frameworks…"
venv_pip \
  pydantic-ai \
  crewai \
  "autogen-agentchat>=0.4" \
  2>/dev/null || {
  log_warn "Agent framework batch install failed. Trying individually…"
  for pkg in pydantic-ai crewai autogen-agentchat; do
    venv_pip "${pkg}" 2>/dev/null || log_warn "Could not install ${pkg}"
  done
}

log_ok "Research venv packages installed."

# ---------------------------------------------------------------------------
# 5. Agent Framework Repos
# ---------------------------------------------------------------------------
log_section "Agent Framework Repositories"

clone_repo() {
  local url="$1"
  local dest="$2"
  local name="${3:-$(basename "${dest}")}"
  if [[ ! -d "${dest}" ]]; then
    log_info "Cloning ${name}…"
    git clone --quiet --depth 1 "${url}" "${dest}" && \
      log_ok "${name} cloned to ${dest}" || \
      log_warn "Could not clone ${name} from ${url}"
  else
    log_skip "${name} repo at ${dest}"
  fi
}

clone_repo \
  "https://github.com/Significant-Gravitas/AutoGPT.git" \
  "${FRAMEWORKS_DIR}/AutoGPT" \
  "AutoGPT"

clone_repo \
  "https://github.com/All-Hands-AI/OpenHands.git" \
  "${FRAMEWORKS_DIR}/OpenHands" \
  "OpenHands (OpenDevin)"

clone_repo \
  "https://github.com/AIOS-club/aios.git" \
  "${FRAMEWORKS_DIR}/AgentZero" \
  "AgentZero"

# ---------------------------------------------------------------------------
# 6. API Key Management
# ---------------------------------------------------------------------------
log_section "API Key Management"

AI_KEYS_FILE="${CONFIG_DIR}/ai-keys.sh"
if [[ ! -f "${AI_KEYS_FILE}" ]]; then
  log_info "Creating API key template at ${AI_KEYS_FILE}…"
  cat > "${AI_KEYS_FILE}" << 'KEYS_EOF'
# ~/.config/ai-keys.sh — AI API Key Configuration
# Source this file in your shell: source ~/.config/ai-keys.sh
# Or add to ~/.zshrc: [ -f ~/.config/ai-keys.sh ] && source ~/.config/ai-keys.sh
#
# SECURITY: Never commit this file to git!
# Add to ~/.gitignore: .config/ai-keys.sh

# Anthropic Claude
export ANTHROPIC_API_KEY=""

# OpenAI
export OPENAI_API_KEY=""

# HuggingFace (for private models, datasets)
export HUGGINGFACE_TOKEN=""

# Together AI (fast inference)
export TOGETHER_API_KEY=""

# Groq (ultra-fast inference)
export GROQ_API_KEY=""

# Cohere
export COHERE_API_KEY=""

# Replicate
export REPLICATE_API_TOKEN=""

# LangSmith (LangChain tracing)
export LANGCHAIN_TRACING_V2="false"
export LANGCHAIN_API_KEY=""
export LANGCHAIN_PROJECT="default"
KEYS_EOF
  chmod 600 "${AI_KEYS_FILE}"
  log_ok "API key template created at ${AI_KEYS_FILE}"
else
  log_skip "API key file ${AI_KEYS_FILE}"
fi

# Source in .zshrc
RC_FILE="${HOME}/.zshrc"
[[ ! -f "${RC_FILE}" ]] && RC_FILE="${HOME}/.bashrc"

if ! grep -q "ai-keys.sh" "${RC_FILE}" 2>/dev/null; then
  echo '' >> "${RC_FILE}"
  echo '# AI API Keys' >> "${RC_FILE}"
  echo '[ -f ~/.config/ai-keys.sh ] && source ~/.config/ai-keys.sh' >> "${RC_FILE}"
  log_ok "ai-keys.sh auto-source added to ${RC_FILE}"
else
  log_skip "ai-keys.sh source line in ${RC_FILE}"
fi

# API test script
API_TEST_SCRIPT="${AI_DIR}/test-apis.sh"
if [[ ! -f "${API_TEST_SCRIPT}" ]]; then
  log_info "Creating API test script…"
  cat > "${API_TEST_SCRIPT}" << 'API_TEST_EOF'
#!/usr/bin/env bash
# test-apis.sh — Test configured AI API keys
set -uo pipefail

source "${HOME}/.config/ai-keys.sh" 2>/dev/null || true

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'
BOLD='\033[1m'; RESET='\033[0m'

test_api() {
  local name="$1"
  local key_var="$2"
  local test_url="$3"
  local key_val="${!key_var:-}"

  printf "  %-25s " "${name}:"
  if [[ -z "${key_val}" ]]; then
    echo -e "${YELLOW}⚠️  Key not set (${key_var})${RESET}"
    return
  fi

  local http_code
  http_code=$(curl -s -o /dev/null -w "%{http_code}" \
    -H "Authorization: Bearer ${key_val}" \
    "${test_url}" 2>/dev/null || echo "000")

  case "${http_code}" in
    200|201) echo -e "${GREEN}✅ Valid (HTTP ${http_code})${RESET}" ;;
    401|403) echo -e "${RED}❌ Invalid key (HTTP ${http_code})${RESET}" ;;
    429)     echo -e "${YELLOW}⚠️  Rate limited (HTTP ${http_code}) — key likely valid${RESET}" ;;
    000)     echo -e "${YELLOW}⚠️  Connection failed${RESET}" ;;
    *)       echo -e "${YELLOW}⚠️  HTTP ${http_code}${RESET}" ;;
  esac
}

echo -e "${BOLD}🔑 Testing AI API Keys…${RESET}"
echo ""

test_api "Anthropic (Claude)" "ANTHROPIC_API_KEY" \
  "https://api.anthropic.com/v1/models"

test_api "OpenAI" "OPENAI_API_KEY" \
  "https://api.openai.com/v1/models"

test_api "HuggingFace" "HUGGINGFACE_TOKEN" \
  "https://huggingface.co/api/whoami"

test_api "Groq" "GROQ_API_KEY" \
  "https://api.groq.com/openai/v1/models"

test_api "Together AI" "TOGETHER_API_KEY" \
  "https://api.together.xyz/v1/models"

echo ""

# Ollama
printf "  %-25s " "Ollama (local):"
if curl -s http://localhost:11434/api/tags &>/dev/null 2>&1; then
  MODELS=$(curl -s http://localhost:11434/api/tags | python3 -c \
    "import sys,json; d=json.load(sys.stdin); print(len(d.get('models',[])))" 2>/dev/null || echo "?")
  echo -e "${GREEN}✅ Running (${MODELS} models)${RESET}"
else
  echo -e "${YELLOW}⚠️  Not running. Start with: ollama serve${RESET}"
fi

echo ""
echo -e "Edit keys: ${BOLD}${HOME}/.config/ai-keys.sh${RESET}"
API_TEST_EOF
  chmod +x "${API_TEST_SCRIPT}"
  log_ok "API test script created at ${API_TEST_SCRIPT}"
else
  log_skip "API test script"
fi

# ---------------------------------------------------------------------------
# 7. JupyterLab Configuration
# ---------------------------------------------------------------------------
log_section "JupyterLab Setup"

JUPYTER_CONFIG_DIR="${HOME}/.jupyter"
mkdir -p "${JUPYTER_CONFIG_DIR}"

JUPYTER_CONFIG="${JUPYTER_CONFIG_DIR}/jupyter_lab_config.py"
if [[ ! -f "${JUPYTER_CONFIG}" ]]; then
  log_info "Generating JupyterLab config…"
  "${RESEARCH_ENV}/bin/jupyter" lab --generate-config 2>/dev/null || \
    "${RESEARCH_ENV}/bin/jupyter" notebook --generate-config 2>/dev/null || true

  if [[ -f "${JUPYTER_CONFIG}" ]]; then
    cat >> "${JUPYTER_CONFIG}" << 'JLAB_CONF_EOF'
# WSL2 JupyterLab Configuration
c.ServerApp.ip = '0.0.0.0'
c.ServerApp.port = 8888
c.ServerApp.open_browser = False
c.ServerApp.allow_remote_access = True
c.ServerApp.root_dir = '/home/' + __import__('os').environ.get('USER', 'user') + '/ai/notebooks'
c.ServerApp.token = ''
c.ServerApp.password = ''
c.ServerApp.disable_check_xsrf = False
JLAB_CONF_EOF
    log_ok "JupyterLab config created."
  else
    log_warn "jupyter_lab_config.py not found after generate-config."
  fi
else
  log_skip "JupyterLab config"
fi

# ---------------------------------------------------------------------------
# 8. Starter Notebooks
# ---------------------------------------------------------------------------
log_section "Starter Jupyter Notebooks"

create_notebook() {
  local path="$1"
  local title="$2"
  local cells_json="$3"

  if [[ -f "${path}" ]]; then
    log_skip "Notebook: $(basename "${path}")"
    return
  fi

  cat > "${path}" << NBEOF
{
 "nbformat": 4,
 "nbformat_minor": 5,
 "metadata": {
  "kernelspec": {"display_name": "Python 3","language": "python","name": "python3"},
  "language_info": {"name": "python","version": "3.10.0"}
 },
 "cells": ${cells_json}
}
NBEOF
  log_ok "Created notebook: $(basename "${path}")"
}

# Notebook 1: LLM Quickstart
create_notebook "${NOTEBOOKS_DIR}/01-llm-quickstart.ipynb" "LLM Quickstart" '[
  {"cell_type":"markdown","id":"a1","metadata":{},"source":["# 🤖 LLM Quickstart\n","Quick examples with Anthropic Claude and OpenAI."],"outputs":[]},
  {"cell_type":"code","id":"a2","metadata":{},"source":["import os\n","# Load API keys\n","# from dotenv import load_dotenv; load_dotenv()\n","print(\"ANTHROPIC_API_KEY set:\", bool(os.environ.get(\"ANTHROPIC_API_KEY\"))))\n","print(\"OPENAI_API_KEY set:\", bool(os.environ.get(\"OPENAI_API_KEY\")))"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"a3","metadata":{},"source":["import anthropic\n\n","client = anthropic.Anthropic()  # uses ANTHROPIC_API_KEY env var\n\n","message = client.messages.create(\n","    model=\"claude-opus-4-5\",\n","    max_tokens=1024,\n","    messages=[{\"role\": \"user\", \"content\": \"Explain transformers in 2 sentences.\"}]\n",")\n","print(message.content[0].text)"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"a4","metadata":{},"source":["from openai import OpenAI\n\n","client = OpenAI()  # uses OPENAI_API_KEY env var\n\n","response = client.chat.completions.create(\n","    model=\"gpt-4o-mini\",\n","    messages=[{\"role\": \"user\", \"content\": \"Explain attention mechanism briefly.\"}]\n",")\n","print(response.choices[0].message.content)"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"a5","metadata":{},"source":["# Local Ollama example\n","import requests\n\n","response = requests.post(\"http://localhost:11434/api/generate\",\n","    json={\"model\": \"mistral\", \"prompt\": \"What is RAG?\", \"stream\": False}\n",")\n","if response.ok:\n","    print(response.json()[\"response\"])\n","else:\n","    print(\"Ollama not running. Start with: ollama serve\")"],"outputs":[],"execution_count":null}
]'

# Notebook 2: LangChain RAG
create_notebook "${NOTEBOOKS_DIR}/02-langchain-rag.ipynb" "LangChain RAG" '[
  {"cell_type":"markdown","id":"b1","metadata":{},"source":["# 🔗 LangChain RAG Pipeline\n","Build a Retrieval-Augmented Generation pipeline."],"outputs":[]},
  {"cell_type":"code","id":"b2","metadata":{},"source":["# Install if needed:\n","# !pip install langchain langchain-anthropic chromadb sentence-transformers\n\n","from langchain_anthropic import ChatAnthropic\n","from langchain.text_splitter import RecursiveCharacterTextSplitter\n","from langchain_community.vectorstores import Chroma\n","from langchain_community.embeddings import HuggingFaceEmbeddings\n","from langchain.chains import RetrievalQA\n\n","print(\"Imports OK\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"b3","metadata":{},"source":["# Sample documents\n","docs = [\n","    \"LangChain is a framework for building applications with large language models.\",\n","    \"RAG combines retrieval and generation: find relevant docs, then generate answers.\",\n","    \"ChromaDB is an open-source vector database for AI applications.\",\n","    \"Sentence transformers provide dense vector representations of sentences.\",\n","]\n\n","splitter = RecursiveCharacterTextSplitter(chunk_size=200, chunk_overlap=20)\n","from langchain.docstore.document import Document\n","split_docs = splitter.split_documents([Document(page_content=d) for d in docs])\n","print(f\"Split into {len(split_docs)} chunks\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"b4","metadata":{},"source":["# Build vector store\n","embeddings = HuggingFaceEmbeddings(model_name=\"all-MiniLM-L6-v2\")\n","vectorstore = Chroma.from_documents(split_docs, embeddings)\n","retriever = vectorstore.as_retriever(search_kwargs={\"k\": 3})\n\n","# Query\n","results = retriever.invoke(\"What is RAG?\")\n","for r in results:\n","    print(\"-\", r.page_content[:100])"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"b5","metadata":{},"source":["# Full RAG chain with Claude\n","llm = ChatAnthropic(model=\"claude-haiku-4-5\")\n","qa_chain = RetrievalQA.from_chain_type(llm=llm, retriever=retriever)\n\n","answer = qa_chain.invoke({\"query\": \"How does RAG work?\"})\n","print(answer[\"result\"])"],"outputs":[],"execution_count":null}
]'

# Notebook 3: Agent Demo
create_notebook "${NOTEBOOKS_DIR}/03-agent-demo.ipynb" "Agent Demo" '[
  {"cell_type":"markdown","id":"c1","metadata":{},"source":["# 🕹️ AI Agent Demo\n","Demonstrates agent patterns: tool use, planning, multi-agent."],"outputs":[]},
  {"cell_type":"code","id":"c2","metadata":{},"source":["# Tool-calling agent with Anthropic\n","import anthropic\n","import json\n\n","client = anthropic.Anthropic()\n\n","# Define tools\n","tools = [\n","    {\n","        \"name\": \"calculator\",\n","        \"description\": \"Evaluate a math expression\",\n","        \"input_schema\": {\n","            \"type\": \"object\",\n","            \"properties\": {\"expression\": {\"type\": \"string\", \"description\": \"Math expression to evaluate\"}},\n","            \"required\": [\"expression\"]\n","        }\n","    },\n","    {\n","        \"name\": \"search_web\",\n","        \"description\": \"Search the web for information\",\n","        \"input_schema\": {\n","            \"type\": \"object\",\n","            \"properties\": {\"query\": {\"type\": \"string\"}},\n","            \"required\": [\"query\"]\n","        }\n","    }\n","]\n","print(\"Tools defined:\", [t[\"name\"] for t in tools])"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"c3","metadata":{},"source":["# Simulate tool execution\n","def execute_tool(name, inputs):\n","    if name == \"calculator\":\n","        try:\n","            return str(eval(inputs[\"expression\"], {\"__builtins__\": {}}, {}))\n","        except Exception as e:\n","            return f\"Error: {e}\"\n","    elif name == \"search_web\":\n","        return f\"[Simulated] Top results for '{inputs['query']}': Result 1, Result 2\"\n","    return \"Unknown tool\"\n\n","# Agentic loop\n","def run_agent(user_message: str, max_steps: int = 5):\n","    messages = [{\"role\": \"user\", \"content\": user_message}]\n","    print(f\"User: {user_message}\\n\")\n\n","    for step in range(max_steps):\n","        response = client.messages.create(\n","            model=\"claude-haiku-4-5\",\n","            max_tokens=1024,\n","            tools=tools,\n","            messages=messages\n","        )\n\n","        if response.stop_reason == \"end_turn\":\n","            text = response.content[0].text if response.content else \"\"\n","            print(f\"Agent: {text}\")\n","            return text\n\n","        if response.stop_reason == \"tool_use\":\n","            tool_results = []\n","            for block in response.content:\n","                if block.type == \"tool_use\":\n","                    print(f\"[Tool] {block.name}({block.input})\")\n","                    result = execute_tool(block.name, block.input)\n","                    print(f\"[Result] {result}\")\n","                    tool_results.append({\"type\": \"tool_result\", \"tool_use_id\": block.id, \"content\": result})\n\n","            messages.append({\"role\": \"assistant\", \"content\": response.content})\n","            messages.append({\"role\": \"user\", \"content\": tool_results})\n\n","    return \"Max steps reached\"\n\n","# Test\n","run_agent(\"What is 1337 * 42? Also search for 'AI agents 2024'\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"c4","metadata":{},"source":["# CrewAI multi-agent example\n","try:\n","    from crewai import Agent, Task, Crew\n\n","    researcher = Agent(\n","        role=\"Researcher\",\n","        goal=\"Find accurate information\",\n","        backstory=\"Expert at gathering and synthesizing information\",\n","        verbose=True\n","    )\n\n","    writer = Agent(\n","        role=\"Writer\",\n","        goal=\"Write clear, engaging content\",\n","        backstory=\"Expert technical writer\",\n","        verbose=True\n","    )\n\n","    task1 = Task(description=\"Research the benefits of RAG systems\", agent=researcher, expected_output=\"Key benefits listed\")\n","    task2 = Task(description=\"Write a short blog post based on the research\", agent=writer, expected_output=\"Blog post draft\")\n\n","    crew = Crew(agents=[researcher, writer], tasks=[task1, task2], verbose=True)\n","    # result = crew.kickoff()  # Uncomment to run (requires API key)\n","    print(\"CrewAI crew created successfully!\")\n","except ImportError:\n","    print(\"CrewAI not installed. Run: pip install crewai\")"],"outputs":[],"execution_count":null}
]'

# ---------------------------------------------------------------------------
# 9. JupyterLab Launcher Script
# ---------------------------------------------------------------------------
log_section "Launcher Scripts"

JUPYTER_LAUNCHER="${SCRIPTS_DIR}/jupyter.sh"
if [[ ! -f "${JUPYTER_LAUNCHER}" ]]; then
  log_info "Creating JupyterLab launcher…"
  cat > "${JUPYTER_LAUNCHER}" << JLAUNCHER_EOF
#!/usr/bin/env bash
# jupyter.sh — Start JupyterLab in AI research environment
RESEARCH_ENV="${RESEARCH_ENV}"
NOTEBOOKS_DIR="${NOTEBOOKS_DIR}"

echo "🚀 Starting JupyterLab…"
echo "   Env:  \${RESEARCH_ENV}"
echo "   Notebooks: \${NOTEBOOKS_DIR}"
echo ""
echo "   Access: http://localhost:8888"
echo "   Stop:   Ctrl+C"
echo ""

source "\${RESEARCH_ENV}/bin/activate"
jupyter lab \
  --notebook-dir="\${NOTEBOOKS_DIR}" \
  --ip=0.0.0.0 \
  --port=8888 \
  --no-browser \
  --allow-root 2>&1
JLAUNCHER_EOF
  chmod +x "${JUPYTER_LAUNCHER}"
  log_ok "JupyterLab launcher: ${JUPYTER_LAUNCHER}"
else
  log_skip "JupyterLab launcher"
fi

# ---------------------------------------------------------------------------
# 10. Shell Aliases
# ---------------------------------------------------------------------------
log_section "AI Tool Aliases"

ALIAS_BLOCK='
# ── AI Tools Aliases ────────────────────────────────────────────────────────
AI_RESEARCH_ENV="${HOME}/ai/research-env"

# Aider (AI pair programming)
alias aider="aider --no-auto-commits"

# LLM CLI
alias llm="llm"

# Ollama
alias ollama-start="ollama serve &"
alias ollama-stop="pkill ollama 2>/dev/null || true"
alias ollama-models="${HOME}/ai/ollama-models.sh"
alias ollama-chat="ollama run mistral"

# JupyterLab
alias jup="${HOME}/scripts/jupyter.sh"
alias research="cd ${HOME}/ai && source ${HOME}/ai/research-env/bin/activate && jupyter lab --notebook-dir=${HOME}/ai/notebooks --no-browser --ip=0.0.0.0"

# Research venv
alias ai-env="source ${HOME}/ai/research-env/bin/activate"
alias ai-test="${HOME}/ai/test-apis.sh"

# Navigate to AI dirs
alias ai="cd ~/ai"
alias notebooks="cd ~/ai/notebooks && source ~/ai/research-env/bin/activate && jupyter lab --no-browser"
'

RC_FILE="${HOME}/.zshrc"
[[ ! -f "${RC_FILE}" ]] && RC_FILE="${HOME}/.bashrc"

if ! grep -q "AI Tools Aliases" "${RC_FILE}" 2>/dev/null; then
  echo "${ALIAS_BLOCK}" >> "${RC_FILE}"
  log_ok "AI aliases added to ${RC_FILE}"
else
  log_skip "AI aliases (already in ${RC_FILE})"
fi

# ---------------------------------------------------------------------------
# 11. Completion Summary
# ---------------------------------------------------------------------------
log_section "AI Tools Setup Complete"

print_status() {
  local label="$1"
  local check="${2:-}"
  if [[ -n "${check}" ]] && eval "${check}" &>/dev/null 2>&1; then
    echo -e "  ${GREEN}✅${RESET}  ${label}"
  elif [[ -z "${check}" ]]; then
    echo -e "  ${CYAN}📁${RESET}  ${label}"
  else
    echo -e "  ${YELLOW}⚠️ ${RESET}  ${label} (check manually)"
  fi
}

echo -e "${BOLD}CLI Tools:${RESET}"
print_status "Claude Code"          "command -v claude"
print_status "OpenAI Codex"         "npm list -g @openai/codex 2>/dev/null | grep codex"
print_status "Aider"                "command -v aider"
print_status "LLM CLI"              "command -v llm"
print_status "Ollama"               "command -v ollama"

echo ""
echo -e "${BOLD}Python Environment (${RESEARCH_ENV}):${RESET}"
print_status "PyTorch"              "${RESEARCH_ENV}/bin/python -c 'import torch'"
print_status "Transformers"         "${RESEARCH_ENV}/bin/python -c 'import transformers'"
print_status "LangChain"            "${RESEARCH_ENV}/bin/python -c 'import langchain'"
print_status "OpenAI SDK"           "${RESEARCH_ENV}/bin/python -c 'import openai'"
print_status "Anthropic SDK"        "${RESEARCH_ENV}/bin/python -c 'import anthropic'"
print_status "ChromaDB"             "${RESEARCH_ENV}/bin/python -c 'import chromadb'"
print_status "JupyterLab"           "${RESEARCH_ENV}/bin/jupyter --version"
print_status "CrewAI"               "${RESEARCH_ENV}/bin/python -c 'import crewai'"
print_status "pydantic-ai"          "${RESEARCH_ENV}/bin/python -c 'import pydantic_ai'"

echo ""
echo -e "${BOLD}Frameworks (${FRAMEWORKS_DIR}):${RESET}"
[[ -d "${FRAMEWORKS_DIR}/AutoGPT" ]]    && echo -e "  ${GREEN}✅${RESET}  AutoGPT" || echo -e "  ${YELLOW}⚠️ ${RESET}  AutoGPT"
[[ -d "${FRAMEWORKS_DIR}/OpenHands" ]]  && echo -e "  ${GREEN}✅${RESET}  OpenHands" || echo -e "  ${YELLOW}⚠️ ${RESET}  OpenHands"
[[ -d "${FRAMEWORKS_DIR}/AgentZero" ]]  && echo -e "  ${GREEN}✅${RESET}  AgentZero" || echo -e "  ${YELLOW}⚠️ ${RESET}  AgentZero"

echo ""
echo -e "${BOLD}Notebooks created:${RESET}"
ls "${NOTEBOOKS_DIR}"/*.ipynb 2>/dev/null | while read -r nb; do
  echo -e "  ${CYAN}📓${RESET}  $(basename "${nb}")"
done

echo ""
echo -e "${YELLOW}📝 Next steps:${RESET}"
echo -e "  1. Edit API keys:  ${CONFIG_DIR}/ai-keys.sh"
echo -e "  2. Test APIs:      ${AI_DIR}/test-apis.sh"
echo -e "  3. Pull models:    ${AI_DIR}/ollama-models.sh"
echo -e "  4. Start Jupyter:  jup  (or ~/scripts/jupyter.sh)"
echo -e "  5. Activate venv:  ai-env"
echo ""
echo -e "${GREEN}${BOLD}✅ AI tools setup complete! Reload shell: source ${RC_FILE}${RESET}"
