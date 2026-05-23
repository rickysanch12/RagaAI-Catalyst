#!/usr/bin/env bash
# =============================================================================
# 07-trading-setup.sh — Comprehensive trading environment setup for WSL2
# Installs Python trading stack, infrastructure services, Freqtrade,
# and creates project structure with starter scripts and notebooks.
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

log_info()    { echo -e "${BLUE}[INFO]${RESET}  📈 $*"; }
log_ok()      { echo -e "${GREEN}[  OK]${RESET}  ✅ $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${RESET}  ⚠️  $*"; }
log_error()   { echo -e "${RED}[ERR ]${RESET}  ❌ $*" >&2; }
log_section() {
  echo -e "\n${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}"
  echo -e "${BOLD}${CYAN}  💹 $*${RESET}"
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

TRADING_DIR="${HOME}/trading"
TRADING_ENV="${TRADING_DIR}/trading-env"
FREQTRADE_DIR="${TRADING_DIR}/freqtrade"
RESEARCH_DIR="${TRADING_DIR}/research"
STRATEGIES_DIR="${TRADING_DIR}/strategies"
DATA_DIR="${TRADING_DIR}/data"
BACKTEST_DIR="${TRADING_DIR}/backtest-results"
LIVE_DIR="${TRADING_DIR}/live"
SCRIPTS_DIR="${TRADING_DIR}/scripts"
DASHBOARD_DIR="${TRADING_DIR}/dashboard"

# ---------------------------------------------------------------------------
# Helper: check if command exists
# ---------------------------------------------------------------------------
has_cmd() { command -v "$1" &>/dev/null; }

# ---------------------------------------------------------------------------
# Helper: install in trading venv
# ---------------------------------------------------------------------------
venv_pip() {
  "${TRADING_ENV}/bin/pip" install --quiet "$@"
}

# ---------------------------------------------------------------------------
# 0. Directory Structure
# ---------------------------------------------------------------------------
log_section "Creating Trading Directory Structure"

for dir in \
  "${TRADING_DIR}" \
  "${FREQTRADE_DIR}" \
  "${RESEARCH_DIR}" \
  "${STRATEGIES_DIR}" \
  "${DATA_DIR}" \
  "${DATA_DIR}/ohlcv" \
  "${DATA_DIR}/tick" \
  "${DATA_DIR}/alt" \
  "${BACKTEST_DIR}" \
  "${LIVE_DIR}" \
  "${SCRIPTS_DIR}" \
  "${DASHBOARD_DIR}"; do
  if [[ ! -d "${dir}" ]]; then
    mkdir -p "${dir}"
    log_ok "Created ${dir}"
  else
    log_skip "Directory ${dir}"
  fi
done

# ---------------------------------------------------------------------------
# 1. APT: System Dependencies
# ---------------------------------------------------------------------------
log_section "System Dependencies (APT)"

sudo apt-get update -qq

APT_TRADING_PACKAGES=(
  # TA-Lib C library
  libta-lib0
  libta-lib-dev
  ta-lib
  # Database / message queue
  redis-server
  postgresql
  postgresql-contrib
  libpq-dev
  # Python build deps
  python3-dev
  python3-pip
  python3-venv
  build-essential
  libssl-dev
  libffi-dev
  # InfluxDB client deps
  curl
  wget
  gnupg2
  # Misc
  git
  jq
)

MISSING_PKGS=()
for pkg in "${APT_TRADING_PACKAGES[@]}"; do
  dpkg -l "${pkg}" &>/dev/null 2>&1 || MISSING_PKGS+=("${pkg}")
done

if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
  log_info "Installing ${#MISSING_PKGS[@]} APT packages…"
  sudo apt-get install -y -qq \
    -o Dpkg::Options::="--force-confdef" \
    -o Dpkg::Options::="--force-confold" \
    "${MISSING_PKGS[@]}" 2>/dev/null || {
    log_warn "Batch install failed. Trying individually…"
    for pkg in "${MISSING_PKGS[@]}"; do
      sudo apt-get install -y -qq "${pkg}" 2>/dev/null || log_warn "Could not install ${pkg}"
    done
  }
  log_ok "APT packages processed."
else
  log_skip "All APT trading packages"
fi

# TA-Lib Python wrapper needs the C library first
# If ta-lib pkg wasn't available, try building from source
if ! ldconfig -p 2>/dev/null | grep -q "libta_lib" && \
   ! ldconfig -p 2>/dev/null | grep -q "libta-lib"; then
  log_info "TA-Lib C library not found via apt, building from source…"
  TA_TMP=$(mktemp -d)
  curl -fsSL "https://github.com/ta-lib/ta-lib/releases/download/v0.4.0/ta-lib-0.4.0-src.tar.gz" \
    -o "${TA_TMP}/ta-lib.tar.gz" 2>/dev/null || {
    curl -fsSL "https://sourceforge.net/projects/ta-lib/files/ta-lib/0.4.0/ta-lib-0.4.0-src.tar.gz/download" \
      -o "${TA_TMP}/ta-lib.tar.gz" 2>/dev/null || log_warn "Could not download TA-Lib source"
  }
  if [[ -f "${TA_TMP}/ta-lib.tar.gz" ]]; then
    tar -xzf "${TA_TMP}/ta-lib.tar.gz" -C "${TA_TMP}"
    cd "${TA_TMP}/ta-lib" 2>/dev/null || true
    if [[ -f "configure" ]]; then
      ./configure --prefix=/usr 2>/dev/null && \
        make -j"$(nproc)" 2>/dev/null && \
        sudo make install 2>/dev/null && \
        sudo ldconfig && \
        log_ok "TA-Lib C library built from source." || \
        log_warn "TA-Lib source build failed. TA-Lib Python wrapper may fail."
    fi
    cd - >/dev/null
  fi
  rm -rf "${TA_TMP}"
fi

# ---------------------------------------------------------------------------
# 2. Trading Python Virtual Environment
# ---------------------------------------------------------------------------
log_section "Trading Python Virtual Environment"

if [[ ! -d "${TRADING_ENV}" ]]; then
  log_info "Creating trading venv at ${TRADING_ENV}…"
  python3 -m venv "${TRADING_ENV}"
  log_ok "Trading venv created."
else
  log_skip "Trading venv at ${TRADING_ENV}"
fi

# Upgrade pip
log_info "Upgrading pip in trading venv…"
"${TRADING_ENV}/bin/pip" install --quiet --upgrade pip setuptools wheel

# --- Exchange Connectivity ---
log_info "Installing exchange connectivity libraries…"
venv_pip \
  ccxt \
  python-binance \
  alpaca-trade-api \
  2>/dev/null || log_warn "Some exchange libs failed"

# --- Market Data ---
log_info "Installing market data libraries…"
venv_pip \
  yfinance \
  pandas-datareader \
  2>/dev/null || log_warn "Some market data libs failed"

# --- Core Scientific Stack ---
log_info "Installing scientific computing stack…"
venv_pip \
  pandas \
  numpy \
  scipy \
  statsmodels \
  2>/dev/null || log_warn "Scientific stack install failed"

# --- Technical Analysis ---
log_info "Installing technical analysis libraries…"
venv_pip pandas-ta 2>/dev/null || log_warn "pandas-ta install failed"

# TA-Lib Python wrapper (may fail if C library missing)
venv_pip TA-Lib 2>/dev/null || {
  log_warn "TA-Lib Python wrapper failed (C library may be missing)."
  log_info "After installing libta-lib-dev, run: source ${TRADING_ENV}/bin/activate && pip install TA-Lib"
}

# --- Backtesting Frameworks ---
log_info "Installing backtesting frameworks…"
venv_pip backtrader 2>/dev/null || log_warn "backtrader install failed"
venv_pip vectorbt 2>/dev/null || log_warn "vectorbt install failed"
venv_pip zipline-reloaded 2>/dev/null || log_warn "zipline-reloaded install failed (complex deps)"
venv_pip pyfolio-reloaded 2>/dev/null || log_warn "pyfolio-reloaded install failed"

# --- Quantitative Finance ---
log_info "Installing quantitative finance libraries…"
venv_pip \
  quantlib \
  arch \
  hurst \
  filterpy \
  2>/dev/null || {
  log_warn "Some quant finance libs failed. Trying individually…"
  for pkg in quantlib arch hurst filterpy; do
    venv_pip "${pkg}" 2>/dev/null || log_warn "Could not install ${pkg}"
  done
}

# --- Machine Learning ---
log_info "Installing ML libraries for trading…"
venv_pip \
  scikit-learn \
  xgboost \
  lightgbm \
  2>/dev/null || log_warn "Some ML libraries failed"

# --- Dashboard / Visualization ---
log_info "Installing visualization and dashboard tools…"
venv_pip \
  plotly \
  dash \
  streamlit \
  matplotlib \
  seaborn \
  jupyter \
  jupyterlab \
  ipywidgets \
  2>/dev/null || log_warn "Some dashboard libs failed"

# --- Infrastructure / Scheduling ---
log_info "Installing infrastructure libraries…"
venv_pip \
  redis \
  celery \
  influxdb-client \
  schedule \
  2>/dev/null || log_warn "Some infrastructure libs failed"

# PostgreSQL adapter
venv_pip psycopg2-binary 2>/dev/null || log_warn "psycopg2-binary failed"

# Alerts
venv_pip python-telegram-bot 2>/dev/null || log_warn "python-telegram-bot install failed"

log_ok "Trading venv packages installed."

# ---------------------------------------------------------------------------
# 3. Freqtrade
# ---------------------------------------------------------------------------
log_section "Freqtrade Trading Bot"

if [[ ! -f "${FREQTRADE_DIR}/freqtrade/__main__.py" ]] && \
   ! has_cmd freqtrade; then
  log_info "Cloning Freqtrade…"
  git clone --quiet --depth 1 https://github.com/freqtrade/freqtrade.git \
    "${FREQTRADE_DIR}/repo" 2>/dev/null || {
    log_warn "Freqtrade clone failed."
  }

  if [[ -d "${FREQTRADE_DIR}/repo" ]]; then
    log_info "Running Freqtrade setup script…"
    cd "${FREQTRADE_DIR}/repo"
    bash setup.sh -i 2>/dev/null || {
      log_warn "Freqtrade setup.sh failed. Installing via pip in trading venv…"
      venv_pip freqtrade 2>/dev/null || log_warn "freqtrade pip install failed"
    }
    cd - >/dev/null

    # Download sample config
    if has_cmd freqtrade || [[ -f "${FREQTRADE_DIR}/repo/freqtrade/__main__.py" ]]; then
      log_info "Downloading Freqtrade sample config…"
      curl -fsSL \
        "https://raw.githubusercontent.com/freqtrade/freqtrade/stable/config_examples/config_bittrex.example.json" \
        -o "${FREQTRADE_DIR}/config-example.json" 2>/dev/null || true
      log_ok "Freqtrade sample config downloaded."
    fi
  fi
else
  log_skip "Freqtrade"
fi

# Freqtrade dry-run launch script
FREQTRADE_START="${FREQTRADE_DIR}/start-dry-run.sh"
if [[ ! -f "${FREQTRADE_START}" ]]; then
  log_info "Creating Freqtrade dry-run start script…"
  cat > "${FREQTRADE_START}" << 'FT_START_EOF'
#!/usr/bin/env bash
# start-dry-run.sh — Start Freqtrade in paper trading (dry-run) mode
# Requires: freqtrade installed, config.json present

set -euo pipefail

FREQTRADE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${FREQTRADE_DIR}/config.json"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BOLD='\033[1m'; RESET='\033[0m'

if [[ ! -f "${CONFIG}" ]]; then
  echo -e "${YELLOW}⚠️  config.json not found at ${CONFIG}${RESET}"
  echo ""
  echo "To create one:"
  if command -v freqtrade &>/dev/null; then
    echo "  freqtrade new-config --config ${CONFIG}"
  elif [[ -f "${FREQTRADE_DIR}/repo/freqtrade/__main__.py" ]]; then
    echo "  python ${FREQTRADE_DIR}/repo/freqtrade/__main__.py new-config --config ${CONFIG}"
  fi
  echo ""
  echo "Or copy the example:"
  echo "  cp ${FREQTRADE_DIR}/config-example.json ${CONFIG}"
  exit 1
fi

FREQTRADE_CMD="freqtrade"
if ! command -v freqtrade &>/dev/null; then
  if [[ -f "${FREQTRADE_DIR}/repo/freqtrade/__main__.py" ]]; then
    FREQTRADE_CMD="python ${FREQTRADE_DIR}/repo/freqtrade/__main__.py"
  elif [[ -f "${HOME}/trading/trading-env/bin/freqtrade" ]]; then
    FREQTRADE_CMD="${HOME}/trading/trading-env/bin/freqtrade"
  else
    echo -e "${RED}❌ freqtrade not found${RESET}"
    exit 1
  fi
fi

echo -e "${BOLD}${GREEN}💹 Starting Freqtrade (DRY RUN)…${RESET}"
echo -e "${YELLOW}📁 Config: ${CONFIG}${RESET}"
echo -e "${YELLOW}⚠️  This is PAPER TRADING — no real money involved${RESET}"
echo ""

${FREQTRADE_CMD} trade \
  --dry-run \
  --config "${CONFIG}" \
  --logfile "${FREQTRADE_DIR}/dry-run.log" \
  "$@"
FT_START_EOF
  chmod +x "${FREQTRADE_START}"
  log_ok "Freqtrade dry-run script: ${FREQTRADE_START}"
else
  log_skip "Freqtrade start script"
fi

# Sample strategy template
SAMPLE_STRATEGY="${STRATEGIES_DIR}/SampleStrategy.py"
if [[ ! -f "${SAMPLE_STRATEGY}" ]]; then
  log_info "Creating sample strategy template…"
  cat > "${SAMPLE_STRATEGY}" << 'STRATEGY_EOF'
# SampleStrategy.py — Freqtrade Strategy Template
# Docs: https://www.freqtrade.io/en/stable/strategy-customization/

from freqtrade.strategy import IStrategy, informative
from pandas import DataFrame
import talib.abstract as ta
import freqtrade.vendor.qtpylib.indicators as qtpylib


class SampleStrategy(IStrategy):
    """
    A simple EMA crossover strategy template.
    Replace with your own logic.
    """

    # Strategy metadata
    INTERFACE_VERSION = 3
    timeframe = "5m"
    stoploss = -0.10
    trailing_stop = True
    trailing_stop_positive = 0.02
    trailing_stop_positive_offset = 0.04
    trailing_only_offset_is_reached = True
    minimal_roi = {"120": 0.0, "60": 0.01, "30": 0.02, "0": 0.04}
    use_exit_signal = True
    exit_profit_only = False
    ignore_roi_if_entry_signal = False
    process_only_new_candles = True
    startup_candle_count = 50
    can_short = False

    def populate_indicators(self, dataframe: DataFrame, metadata: dict) -> DataFrame:
        # EMA
        dataframe["ema_short"] = ta.EMA(dataframe, timeperiod=10)
        dataframe["ema_long"] = ta.EMA(dataframe, timeperiod=50)
        # RSI
        dataframe["rsi"] = ta.RSI(dataframe, timeperiod=14)
        # MACD
        macd = ta.MACD(dataframe)
        dataframe["macd"] = macd["macd"]
        dataframe["macdsignal"] = macd["macdsignal"]
        dataframe["macdhist"] = macd["macdhist"]
        # Bollinger Bands
        bollinger = qtpylib.bollinger_bands(dataframe["close"], window=20, stds=2)
        dataframe["bb_lower"] = bollinger["lower"]
        dataframe["bb_mid"] = bollinger["mid"]
        dataframe["bb_upper"] = bollinger["upper"]
        dataframe["bb_percent"] = (dataframe["close"] - dataframe["bb_lower"]) / \
                                   (dataframe["bb_upper"] - dataframe["bb_lower"])
        return dataframe

    def populate_entry_trend(self, dataframe: DataFrame, metadata: dict) -> DataFrame:
        dataframe.loc[
            (
                qtpylib.crossed_above(dataframe["ema_short"], dataframe["ema_long"])
                & (dataframe["rsi"] < 70)
                & (dataframe["volume"] > 0)
            ),
            "enter_long",
        ] = 1
        return dataframe

    def populate_exit_trend(self, dataframe: DataFrame, metadata: dict) -> DataFrame:
        dataframe.loc[
            (
                qtpylib.crossed_below(dataframe["ema_short"], dataframe["ema_long"])
                | (dataframe["rsi"] > 80)
            ),
            "exit_long",
        ] = 1
        return dataframe
STRATEGY_EOF
  log_ok "Sample strategy: ${SAMPLE_STRATEGY}"
else
  log_skip "Sample strategy template"
fi

# ---------------------------------------------------------------------------
# 4. Infrastructure: Redis
# ---------------------------------------------------------------------------
log_section "Redis"

if systemctl is-active --quiet redis-server 2>/dev/null || \
   systemctl is-active --quiet redis 2>/dev/null; then
  log_skip "Redis (already running)"
else
  log_info "Starting Redis…"
  sudo systemctl enable redis-server 2>/dev/null || \
    sudo systemctl enable redis 2>/dev/null || true
  sudo systemctl start redis-server 2>/dev/null || \
    sudo systemctl start redis 2>/dev/null || {
    log_warn "Could not start Redis via systemctl. Start manually: sudo service redis-server start"
  }
  redis-cli ping 2>/dev/null | grep -q "PONG" && \
    log_ok "Redis is running." || log_warn "Redis ping failed."
fi

# ---------------------------------------------------------------------------
# 5. Infrastructure: PostgreSQL
# ---------------------------------------------------------------------------
log_section "PostgreSQL"

if systemctl is-active --quiet postgresql 2>/dev/null; then
  log_skip "PostgreSQL (already running)"
else
  log_info "Starting PostgreSQL…"
  sudo systemctl enable postgresql 2>/dev/null || true
  sudo systemctl start postgresql 2>/dev/null || {
    sudo service postgresql start 2>/dev/null || \
      log_warn "Could not start PostgreSQL. Try: sudo service postgresql start"
  }
fi

# Create trading database (idempotent)
DB_SETUP_DONE="${TRADING_DIR}/.pg-setup-done"
if [[ ! -f "${DB_SETUP_DONE}" ]]; then
  log_info "Setting up trading PostgreSQL database…"
  sudo -u postgres psql 2>/dev/null << 'PGSQL_EOF' || log_warn "PostgreSQL DB setup failed (run manually if needed)"
-- Create trading user
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'trader') THEN
    CREATE ROLE trader WITH LOGIN PASSWORD 'trading_password_change_me';
  END IF;
END $$;

-- Create databases
SELECT 'CREATE DATABASE trading_db OWNER trader' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'trading_db')\gexec
SELECT 'CREATE DATABASE backtest_db OWNER trader' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'backtest_db')\gexec

-- Grant privileges
GRANT ALL PRIVILEGES ON DATABASE trading_db TO trader;
GRANT ALL PRIVILEGES ON DATABASE backtest_db TO trader;

\echo 'PostgreSQL trading setup complete!'
PGSQL_EOF
  touch "${DB_SETUP_DONE}"
  log_ok "PostgreSQL trading DB configured."
  log_warn "Change the trader password! Edit: sudo -u postgres psql -c \"ALTER USER trader PASSWORD 'new_password';\""
else
  log_skip "PostgreSQL trading DB (already set up)"
fi

# ---------------------------------------------------------------------------
# 6. InfluxDB (Time Series)
# ---------------------------------------------------------------------------
log_section "InfluxDB (optional — time series DB)"

if ! has_cmd influx; then
  log_info "Installing InfluxDB OSS v2…"
  INFLUX_INSTALL_SUCCESS=false

  # Try official repo
  if curl -fsSL https://repos.influxdata.com/influxdata-archive_compat.key \
       | sudo gpg --dearmor -o /etc/apt/trusted.gpg.d/influxdata-archive_compat.gpg 2>/dev/null; then
    echo 'deb [signed-by=/etc/apt/trusted.gpg.d/influxdata-archive_compat.gpg] https://repos.influxdata.com/debian stable main' \
      | sudo tee /etc/apt/sources.list.d/influxdata.list >/dev/null
    sudo apt-get update -qq 2>/dev/null && \
      sudo apt-get install -y -qq influxdb2 influxdb2-cli 2>/dev/null && \
      INFLUX_INSTALL_SUCCESS=true
  fi

  if "${INFLUX_INSTALL_SUCCESS}"; then
    log_ok "InfluxDB installed."
    sudo systemctl enable influxdb 2>/dev/null || true
    sudo systemctl start influxdb 2>/dev/null || \
      log_warn "Could not autostart InfluxDB."
  else
    log_warn "InfluxDB install failed. Use Docker: see docker-compose.yml in ${TRADING_DIR}"
  fi
else
  log_skip "InfluxDB"
fi

# ---------------------------------------------------------------------------
# 7. Docker Compose for Trading Stack
# ---------------------------------------------------------------------------
log_section "Docker Compose: Trading Infrastructure"

DOCKER_COMPOSE_FILE="${TRADING_DIR}/docker-compose.yml"
if [[ ! -f "${DOCKER_COMPOSE_FILE}" ]]; then
  log_info "Creating docker-compose.yml for trading stack…"
  cat > "${DOCKER_COMPOSE_FILE}" << 'DC_EOF'
# docker-compose.yml — Trading Infrastructure Stack
# Usage: docker compose up -d
# Access:
#   Grafana:   http://localhost:3000  (admin/admin)
#   InfluxDB:  http://localhost:8086
#   Redis:     localhost:6379
#   Postgres:  localhost:5432

version: "3.8"

services:
  # PostgreSQL — trade data, strategy results
  postgres:
    image: postgres:15-alpine
    container_name: trading-postgres
    restart: unless-stopped
    environment:
      POSTGRES_USER: trader
      POSTGRES_PASSWORD: trading_password_change_me
      POSTGRES_DB: trading_db
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./scripts/init-db.sql:/docker-entrypoint-initdb.d/init.sql
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U trader"]
      interval: 10s
      timeout: 5s
      retries: 5

  # Redis — live data caching, pub/sub for signals
  redis:
    image: redis:7-alpine
    container_name: trading-redis
    restart: unless-stopped
    command: redis-server --appendonly yes --maxmemory 512mb --maxmemory-policy allkeys-lru
    volumes:
      - redis_data:/data
    ports:
      - "6379:6379"
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  # InfluxDB — OHLCV time series, indicators
  influxdb:
    image: influxdb:2
    container_name: trading-influxdb
    restart: unless-stopped
    environment:
      DOCKER_INFLUXDB_INIT_MODE: setup
      DOCKER_INFLUXDB_INIT_USERNAME: admin
      DOCKER_INFLUXDB_INIT_PASSWORD: adminpassword_change_me
      DOCKER_INFLUXDB_INIT_ORG: trading
      DOCKER_INFLUXDB_INIT_BUCKET: market_data
      DOCKER_INFLUXDB_INIT_RETENTION: 365d
    volumes:
      - influxdb_data:/var/lib/influxdb2
    ports:
      - "8086:8086"

  # Grafana — dashboards for PnL, drawdown, signals
  grafana:
    image: grafana/grafana:latest
    container_name: trading-grafana
    restart: unless-stopped
    environment:
      GF_SECURITY_ADMIN_PASSWORD: admin
      GF_USERS_ALLOW_SIGN_UP: "false"
      GF_INSTALL_PLUGINS: grafana-clock-panel,grafana-simple-json-datasource
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/dashboards:/var/lib/grafana/dashboards
    ports:
      - "3000:3000"
    depends_on:
      - influxdb
      - postgres

volumes:
  postgres_data:
  redis_data:
  influxdb_data:
  grafana_data:
DC_EOF
  log_ok "docker-compose.yml created at ${TRADING_DIR}"
else
  log_skip "docker-compose.yml"
fi

# ---------------------------------------------------------------------------
# 8. Trading Scripts
# ---------------------------------------------------------------------------
log_section "Trading Helper Scripts"

# --- fetch-data.py ---
cat > "${SCRIPTS_DIR}/fetch-data.py" << 'FETCH_EOF'
#!/usr/bin/env python3
"""
fetch-data.py — Download OHLCV candlestick data via ccxt
Usage: python fetch-data.py --exchange binance --symbol BTC/USDT --timeframe 1h --limit 1000
"""

import argparse
import json
import os
import sys
from datetime import datetime
from pathlib import Path

def fetch_ohlcv(exchange_id: str, symbol: str, timeframe: str, limit: int, output_dir: str):
    try:
        import ccxt
    except ImportError:
        print("ERROR: ccxt not installed. Run: pip install ccxt")
        sys.exit(1)

    try:
        import pandas as pd
    except ImportError:
        print("ERROR: pandas not installed.")
        sys.exit(1)

    print(f"📡 Connecting to {exchange_id}…")
    exchange_class = getattr(ccxt, exchange_id)
    exchange = exchange_class({
        "enableRateLimit": True,
        "timeout": 30000,
    })

    if not exchange.has.get("fetchOHLCV"):
        print(f"ERROR: {exchange_id} does not support OHLCV data")
        sys.exit(1)

    print(f"📥 Fetching {limit}x {timeframe} candles for {symbol}…")
    ohlcv = exchange.fetch_ohlcv(symbol, timeframe, limit=limit)

    df = pd.DataFrame(ohlcv, columns=["timestamp", "open", "high", "low", "close", "volume"])
    df["datetime"] = pd.to_datetime(df["timestamp"], unit="ms")
    df = df.set_index("datetime")

    # Save
    output_path = Path(output_dir)
    output_path.mkdir(parents=True, exist_ok=True)
    filename = f"{exchange_id}_{symbol.replace('/', '_')}_{timeframe}_{datetime.now():%Y%m%d}.csv"
    filepath = output_path / filename
    df.to_csv(filepath)

    print(f"✅ Saved {len(df)} candles to {filepath}")
    print(f"   Period: {df.index[0]} → {df.index[-1]}")
    print(f"   Last close: {df['close'].iloc[-1]:.6f}")
    return filepath

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Download OHLCV data")
    parser.add_argument("--exchange", default="binance", help="Exchange ID (default: binance)")
    parser.add_argument("--symbol", default="BTC/USDT", help="Symbol (default: BTC/USDT)")
    parser.add_argument("--timeframe", default="1h", help="Timeframe (default: 1h)")
    parser.add_argument("--limit", type=int, default=1000, help="Candles to fetch (default: 1000)")
    parser.add_argument("--output", default=os.path.expanduser("~/trading/data/ohlcv"),
                       help="Output directory")
    args = parser.parse_args()

    fetch_ohlcv(args.exchange, args.symbol, args.timeframe, args.limit, args.output)
FETCH_EOF
chmod +x "${SCRIPTS_DIR}/fetch-data.py"
log_ok "Created fetch-data.py"

# --- backtest.sh ---
cat > "${SCRIPTS_DIR}/backtest.sh" << 'BT_EOF'
#!/usr/bin/env bash
# backtest.sh — Run Freqtrade backtests
# Usage: ./backtest.sh [strategy] [timeframe] [days]

set -euo pipefail

STRATEGY="${1:-SampleStrategy}"
TIMEFRAME="${2:-5m}"
DAYS="${3:-90}"
TRADING_DIR="${HOME}/trading"
FREQTRADE_DIR="${TRADING_DIR}/freqtrade"
RESULTS_DIR="${TRADING_DIR}/backtest-results"

BOLD='\033[1m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; RESET='\033[0m'

mkdir -p "${RESULTS_DIR}"

echo -e "${BOLD}${BLUE}📊 Running backtest: ${STRATEGY} | ${TIMEFRAME} | ${DAYS} days${RESET}"

FT_CMD=""
command -v freqtrade &>/dev/null && FT_CMD="freqtrade"
[[ -f "${FREQTRADE_DIR}/repo/freqtrade/__main__.py" ]] && \
  FT_CMD="python ${FREQTRADE_DIR}/repo/freqtrade/__main__.py"
[[ -f "${TRADING_DIR}/trading-env/bin/freqtrade" ]] && \
  FT_CMD="${TRADING_DIR}/trading-env/bin/freqtrade"

if [[ -z "${FT_CMD}" ]]; then
  echo -e "${YELLOW}⚠️  freqtrade not found. Ensure it's installed.${RESET}"
  exit 1
fi

CONFIG="${FREQTRADE_DIR}/config.json"
if [[ ! -f "${CONFIG}" ]]; then
  echo -e "${YELLOW}⚠️  Config not found at ${CONFIG}${RESET}"
  exit 1
fi

RESULT_NAME="${STRATEGY}_${TIMEFRAME}_${DAYS}d_$(date +%Y%m%d_%H%M%S)"

${FT_CMD} backtesting \
  --strategy "${STRATEGY}" \
  --strategy-path "${TRADING_DIR}/strategies" \
  --config "${CONFIG}" \
  --timeframe "${TIMEFRAME}" \
  --timerange "$(date -d "${DAYS} days ago" +%Y%m%d)-" \
  --export trades \
  --export-filename "${RESULTS_DIR}/${RESULT_NAME}.json" \
  "$@"

echo ""
echo -e "${GREEN}✅ Backtest complete! Results: ${RESULTS_DIR}/${RESULT_NAME}.json${RESET}"
BT_EOF
chmod +x "${SCRIPTS_DIR}/backtest.sh"
log_ok "Created backtest.sh"

# --- dashboard.sh ---
cat > "${SCRIPTS_DIR}/dashboard.sh" << DASH_EOF
#!/usr/bin/env bash
# dashboard.sh — Launch Streamlit trading dashboard
set -euo pipefail

TRADING_DIR="${TRADING_DIR}"
TRADING_ENV="${TRADING_ENV}"
DASHBOARD="${TRADING_DIR}/dashboard/app.py"

BOLD='\033[1m'; GREEN='\033[0;32m'; RESET='\033[0m'

echo -e "\${BOLD}\${GREEN}📊 Starting trading dashboard…\${RESET}"
echo -e "   Access: http://localhost:8501"
echo ""

source "\${TRADING_ENV}/bin/activate"
streamlit run "\${DASHBOARD}" --server.port 8501 --server.address 0.0.0.0
DASH_EOF
chmod +x "${SCRIPTS_DIR}/dashboard.sh"
log_ok "Created dashboard.sh"

# --- alerts.py ---
cat > "${SCRIPTS_DIR}/alerts.py" << 'ALERTS_EOF'
#!/usr/bin/env python3
"""
alerts.py — Send trading alerts via Telegram or Discord
Usage: python alerts.py --telegram "Trade signal: BTC/USDT LONG @ 45000"
       python alerts.py --discord "Drawdown alert: -5%"
Set env vars: TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, DISCORD_WEBHOOK_URL
"""

import argparse
import os
import sys

def send_telegram(message: str, token: str, chat_id: str) -> bool:
    try:
        import requests
        url = f"https://api.telegram.org/bot{token}/sendMessage"
        resp = requests.post(url, json={"chat_id": chat_id, "text": message, "parse_mode": "Markdown"})
        return resp.ok
    except Exception as e:
        print(f"Telegram error: {e}")
        return False

def send_discord(message: str, webhook_url: str) -> bool:
    try:
        import requests
        resp = requests.post(webhook_url, json={"content": message})
        return resp.ok
    except Exception as e:
        print(f"Discord error: {e}")
        return False

def main():
    parser = argparse.ArgumentParser(description="Send trading alerts")
    parser.add_argument("message", help="Alert message")
    parser.add_argument("--telegram", action="store_true", help="Send via Telegram")
    parser.add_argument("--discord", action="store_true", help="Send via Discord webhook")
    args = parser.parse_args()

    if not args.telegram and not args.discord:
        args.telegram = True
        args.discord = True

    sent = False
    if args.telegram:
        token = os.environ.get("TELEGRAM_BOT_TOKEN", "")
        chat_id = os.environ.get("TELEGRAM_CHAT_ID", "")
        if token and chat_id:
            ok = send_telegram(args.message, token, chat_id)
            print(f"Telegram: {'✅ sent' if ok else '❌ failed'}")
            sent = sent or ok
        else:
            print("Telegram: ⚠️  TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID not set")

    if args.discord:
        webhook = os.environ.get("DISCORD_WEBHOOK_URL", "")
        if webhook:
            ok = send_discord(args.message, webhook)
            print(f"Discord: {'✅ sent' if ok else '❌ failed'}")
            sent = sent or ok
        else:
            print("Discord: ⚠️  DISCORD_WEBHOOK_URL not set")

    sys.exit(0 if sent else 1)

if __name__ == "__main__":
    main()
ALERTS_EOF
chmod +x "${SCRIPTS_DIR}/alerts.py"
log_ok "Created alerts.py"

# ---------------------------------------------------------------------------
# 9. Streamlit Dashboard App
# ---------------------------------------------------------------------------
DASHBOARD_APP="${DASHBOARD_DIR}/app.py"
if [[ ! -f "${DASHBOARD_APP}" ]]; then
  log_info "Creating Streamlit dashboard…"
  cat > "${DASHBOARD_APP}" << 'STREAMLIT_EOF'
"""
app.py — Trading Dashboard (Streamlit)
Run: streamlit run app.py
"""

import streamlit as st
import pandas as pd
import numpy as np
import plotly.graph_objects as go
from plotly.subplots import make_subplots
from datetime import datetime, timedelta

st.set_page_config(
    page_title="Trading Dashboard",
    page_icon="📈",
    layout="wide",
    initial_sidebar_state="expanded",
)

# Sidebar
st.sidebar.title("📊 Trading Dashboard")
symbol = st.sidebar.selectbox("Symbol", ["BTC/USDT", "ETH/USDT", "SOL/USDT"])
timeframe = st.sidebar.selectbox("Timeframe", ["1m", "5m", "15m", "1h", "4h", "1d"])
days = st.sidebar.slider("Days of data", 1, 365, 30)

st.title(f"📈 {symbol} — {timeframe}")

# Generate sample OHLCV data (replace with real data feed)
@st.cache_data(ttl=60)
def get_sample_data(symbol, days):
    np.random.seed(42)
    n = days * 24
    dates = pd.date_range(end=datetime.now(), periods=n, freq="1h")
    price = 45000
    prices = [price]
    for _ in range(n - 1):
        price *= 1 + np.random.normal(0, 0.002)
        prices.append(price)
    df = pd.DataFrame({
        "datetime": dates,
        "open": prices,
        "high": [p * (1 + abs(np.random.normal(0, 0.005))) for p in prices],
        "low": [p * (1 - abs(np.random.normal(0, 0.005))) for p in prices],
        "close": [p * (1 + np.random.normal(0, 0.002)) for p in prices],
        "volume": np.random.lognormal(10, 1, n),
    })
    df = df.set_index("datetime")
    return df

df = get_sample_data(symbol, days)
df["ema20"] = df["close"].ewm(span=20).mean()
df["ema50"] = df["close"].ewm(span=50).mean()
df["rsi"] = 100 - (100 / (1 + df["close"].pct_change().apply(lambda x: max(x, 0)).rolling(14).mean() /
                           df["close"].pct_change().apply(lambda x: abs(min(x, 0))).rolling(14).mean()))

# Metrics
col1, col2, col3, col4 = st.columns(4)
latest = df["close"].iloc[-1]
change = (df["close"].iloc[-1] / df["close"].iloc[-2] - 1) * 100
vol = df["volume"].iloc[-24:].sum()
col1.metric("Price", f"${latest:,.2f}", f"{change:+.2f}%")
col2.metric("24h Volume", f"${vol/1e6:.1f}M")
col3.metric("24h High", f"${df['high'].iloc[-24:].max():,.2f}")
col4.metric("24h Low", f"${df['low'].iloc[-24:].min():,.2f}")

# Candlestick chart
fig = make_subplots(rows=2, cols=1, shared_xaxes=True,
                    vertical_spacing=0.05, row_heights=[0.75, 0.25])

fig.add_trace(go.Candlestick(
    x=df.index, open=df["open"], high=df["high"],
    low=df["low"], close=df["close"], name="OHLCV",
    increasing_line_color="lime", decreasing_line_color="red"
), row=1, col=1)
fig.add_trace(go.Scatter(x=df.index, y=df["ema20"], name="EMA 20",
                          line=dict(color="orange", width=1)), row=1, col=1)
fig.add_trace(go.Scatter(x=df.index, y=df["ema50"], name="EMA 50",
                          line=dict(color="blue", width=1)), row=1, col=1)
fig.add_trace(go.Bar(x=df.index, y=df["volume"], name="Volume",
                      marker_color="rgba(100,100,255,0.3)"), row=2, col=1)

fig.update_layout(
    template="plotly_dark", height=600, showlegend=True,
    xaxis_rangeslider_visible=False,
)
st.plotly_chart(fig, use_container_width=True)

# RSI
st.subheader("RSI (14)")
fig_rsi = go.Figure()
fig_rsi.add_trace(go.Scatter(x=df.index, y=df["rsi"], name="RSI", line=dict(color="purple")))
fig_rsi.add_hline(y=70, line_dash="dash", line_color="red", annotation_text="Overbought")
fig_rsi.add_hline(y=30, line_dash="dash", line_color="green", annotation_text="Oversold")
fig_rsi.update_layout(template="plotly_dark", height=200)
st.plotly_chart(fig_rsi, use_container_width=True)

st.caption("⚠️  Sample data only. Connect real data sources in get_sample_data().")
STREAMLIT_EOF
  log_ok "Streamlit dashboard created: ${DASHBOARD_APP}"
else
  log_skip "Streamlit dashboard"
fi

# ---------------------------------------------------------------------------
# 10. Research Notebooks
# ---------------------------------------------------------------------------
log_section "Trading Research Notebooks"

create_trading_notebook() {
  local path="$1"
  local cells_json="$2"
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
  log_ok "Created: $(basename "${path}")"
}

# Notebook 1: Market Analysis
create_trading_notebook "${RESEARCH_DIR}/01-market-analysis.ipynb" '[
  {"cell_type":"markdown","id":"m1","metadata":{},"source":["# 📊 Market Analysis\n","Fetch and analyze OHLCV data with technical indicators."],"outputs":[]},
  {"cell_type":"code","id":"m2","metadata":{},"source":["import pandas as pd\nimport numpy as np\nimport yfinance as yf\nimport plotly.graph_objects as go\nfrom plotly.subplots import make_subplots\nimport warnings\nwarnings.filterwarnings(\"ignore\")\n\nprint(\"Libraries loaded\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"m3","metadata":{},"source":["# Fetch data\nsymbol = \"BTC-USD\"\ndf = yf.download(symbol, period=\"90d\", interval=\"1h\", progress=False)\ndf.columns = [c.lower() for c in df.columns]\nprint(f\"Downloaded {len(df)} rows for {symbol}\")\ndf.tail()"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"m4","metadata":{},"source":["# Technical Indicators\ntry:\n    import pandas_ta as ta\n    df.ta.ema(length=20, append=True)\n    df.ta.ema(length=50, append=True)\n    df.ta.rsi(length=14, append=True)\n    df.ta.macd(append=True)\n    df.ta.bbands(length=20, append=True)\n    print(\"Indicators calculated:\", [c for c in df.columns if c not in [\"open\",\"high\",\"low\",\"close\",\"volume\"]])\nexcept ImportError:\n    print(\"pandas_ta not installed\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"m5","metadata":{},"source":["# Interactive chart\nfig = make_subplots(rows=2, cols=1, shared_xaxes=True, row_heights=[0.7, 0.3], vertical_spacing=0.05)\nfig.add_trace(go.Candlestick(x=df.index, open=df[\"open\"], high=df[\"high\"], low=df[\"low\"], close=df[\"close\"], name=\"Price\"), row=1, col=1)\nfig.add_trace(go.Bar(x=df.index, y=df[\"volume\"], name=\"Volume\"), row=2, col=1)\nfig.update_layout(template=\"plotly_dark\", height=500, title=f\"{symbol} Price & Volume\", xaxis_rangeslider_visible=False)\nfig.show()"],"outputs":[],"execution_count":null}
]'

# Notebook 2: Strategy Backtest
create_trading_notebook "${RESEARCH_DIR}/02-strategy-backtest.ipynb" '[
  {"cell_type":"markdown","id":"s1","metadata":{},"source":["# 🔄 Strategy Backtest\n","Backtest a simple EMA crossover strategy with vectorbt."],"outputs":[]},
  {"cell_type":"code","id":"s2","metadata":{},"source":["import pandas as pd\nimport numpy as np\nimport yfinance as yf\nimport warnings\nwarnings.filterwarnings(\"ignore\")\n\n# Fetch data\nsymbol = \"BTC-USD\"\ndf = yf.download(symbol, period=\"180d\", interval=\"1h\", progress=False)\nclose = df[\"Close\"].squeeze()\nprint(f\"{symbol}: {len(close)} bars\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"s3","metadata":{},"source":["# EMA Crossover Signals\nema_fast = close.ewm(span=10).mean()\nema_slow = close.ewm(span=30).mean()\n\nentries = (ema_fast > ema_slow) & (ema_fast.shift(1) <= ema_slow.shift(1))\nexits   = (ema_fast < ema_slow) & (ema_fast.shift(1) >= ema_slow.shift(1))\n\nprint(f\"Entry signals: {entries.sum()}\")\nprint(f\"Exit signals:  {exits.sum()}\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"s4","metadata":{},"source":["# Backtest with vectorbt\ntry:\n    import vectorbt as vbt\n    pf = vbt.Portfolio.from_signals(\n        close,\n        entries=entries,\n        exits=exits,\n        init_cash=10_000,\n        fees=0.001,\n        freq=\"1H\"\n    )\n    print(pf.stats())\n    pf.plot().show()\nexcept ImportError:\n    # Manual backtest\n    capital = 10_000.0\n    position = 0.0\n    trades = []\n    for i in range(1, len(close)):\n        if entries.iloc[i] and position == 0:\n            position = capital / close.iloc[i]\n            entry_price = close.iloc[i]\n        elif exits.iloc[i] and position > 0:\n            pnl = position * (close.iloc[i] - entry_price)\n            trades.append({\"entry\": entry_price, \"exit\": close.iloc[i], \"pnl\": pnl})\n            capital += pnl\n            position = 0\n    print(f\"Trades: {len(trades)}, Final capital: ${capital:.2f}, Return: {(capital/10000-1)*100:.1f}%\")"],"outputs":[],"execution_count":null}
]'

# Notebook 3: ML Signals
create_trading_notebook "${RESEARCH_DIR}/03-ml-signals.ipynb" '[
  {"cell_type":"markdown","id":"ml1","metadata":{},"source":["# 🤖 ML Trading Signals\n","Use ML to predict price direction with feature engineering."],"outputs":[]},
  {"cell_type":"code","id":"ml2","metadata":{},"source":["import pandas as pd\nimport numpy as np\nimport yfinance as yf\nfrom sklearn.ensemble import RandomForestClassifier, GradientBoostingClassifier\nfrom sklearn.model_selection import TimeSeriesSplit, cross_val_score\nfrom sklearn.preprocessing import StandardScaler\nfrom sklearn.metrics import classification_report\nimport warnings\nwarnings.filterwarnings(\"ignore\")\nprint(\"Imports OK\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"ml3","metadata":{},"source":["# Feature Engineering\ndf = yf.download(\"BTC-USD\", period=\"1y\", interval=\"1h\", progress=False)\ndf.columns = [c.lower() for c in df.columns]\n\n# Price features\nfor w in [5, 10, 20, 50]:\n    df[f\"ema_{w}\"] = df[\"close\"].ewm(span=w).mean()\n    df[f\"return_{w}\"] = df[\"close\"].pct_change(w)\n    df[f\"vol_{w}\"] = df[\"close\"].pct_change().rolling(w).std()\n\n# RSI\ndelta = df[\"close\"].diff()\ngain = delta.clip(lower=0).rolling(14).mean()\nloss = (-delta.clip(upper=0)).rolling(14).mean()\ndf[\"rsi\"] = 100 - (100 / (1 + gain / loss))\n\n# Target: will price go up in next N bars?\nN_AHEAD = 5\ndf[\"target\"] = (df[\"close\"].shift(-N_AHEAD) > df[\"close\"]).astype(int)\n\ndf = df.dropna()\nprint(f\"Features shape: {df.shape}, Target distribution: {df['target'].value_counts().to_dict()}\")"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"ml4","metadata":{},"source":["# Train/Test Split (time-aware)\nFEATURES = [c for c in df.columns if c not in [\"open\",\"high\",\"low\",\"close\",\"volume\",\"target\"]]\nX, y = df[FEATURES], df[\"target\"]\n\nsplit_idx = int(len(X) * 0.8)\nX_train, X_test = X.iloc[:split_idx], X.iloc[split_idx:]\ny_train, y_test = y.iloc[:split_idx], y.iloc[split_idx:]\n\nscaler = StandardScaler()\nX_train_s = scaler.fit_transform(X_train)\nX_test_s = scaler.transform(X_test)\n\n# Train\nmodel = RandomForestClassifier(n_estimators=100, max_depth=5, random_state=42, n_jobs=-1)\nmodel.fit(X_train_s, y_train)\n\nprint(f\"Train accuracy: {model.score(X_train_s, y_train):.3f}\")\nprint(f\"Test accuracy:  {model.score(X_test_s, y_test):.3f}\")\nprint(\"\")\nprint(classification_report(y_test, model.predict(X_test_s)))"],"outputs":[],"execution_count":null},
  {"cell_type":"code","id":"ml5","metadata":{},"source":["# Feature Importance\nimportances = pd.Series(model.feature_importances_, index=FEATURES).sort_values(ascending=False)\nprint(\"Top 10 features:\")\nprint(importances.head(10).to_string())"],"outputs":[],"execution_count":null}
]'

# ---------------------------------------------------------------------------
# 11. Requirements.txt
# ---------------------------------------------------------------------------
REQUIREMENTS="${TRADING_DIR}/requirements.txt"
if [[ ! -f "${REQUIREMENTS}" ]]; then
  log_info "Creating requirements.txt…"
  cat > "${REQUIREMENTS}" << 'REQ_EOF'
# Trading Environment Requirements
# Install: pip install -r requirements.txt

# Exchange Connectivity
ccxt>=4.0.0
python-binance>=1.0.0
alpaca-trade-api>=3.0.0

# Market Data
yfinance>=0.2.0
pandas-datareader>=0.10.0

# Core Scientific
pandas>=2.0.0
numpy>=1.24.0
scipy>=1.10.0
statsmodels>=0.14.0

# Technical Analysis
TA-Lib>=0.4.0
pandas-ta>=0.3.14b0

# Backtesting
backtrader>=1.9.78
vectorbt>=0.26.0
pyfolio-reloaded>=0.9.5

# Quantitative Finance
arch>=6.0.0
hurst>=0.0.5
filterpy>=1.4.5

# Machine Learning
scikit-learn>=1.3.0
xgboost>=2.0.0
lightgbm>=4.0.0

# Visualization
plotly>=5.18.0
dash>=2.14.0
streamlit>=1.28.0
matplotlib>=3.7.0
seaborn>=0.13.0

# Jupyter
jupyter>=1.0.0
jupyterlab>=4.0.0
ipywidgets>=8.0.0

# Infrastructure
redis>=5.0.0
celery>=5.3.0
influxdb-client>=3.7.0
psycopg2-binary>=2.9.0
schedule>=1.2.0

# Alerts
python-telegram-bot>=20.0
REQ_EOF
  log_ok "Created requirements.txt"
else
  log_skip "requirements.txt"
fi

# ---------------------------------------------------------------------------
# 12. Shell Aliases
# ---------------------------------------------------------------------------
log_section "Trading Aliases"

ALIAS_BLOCK='
# ── Trading Aliases ─────────────────────────────────────────────────────────
alias trade="cd ~/trading && source ~/trading/trading-env/bin/activate"
alias bt="~/trading/scripts/backtest.sh"
alias dashboard="~/trading/scripts/dashboard.sh"
alias fetch-data="~/trading/trading-env/bin/python ~/trading/scripts/fetch-data.py"
alias freqtrade-dry="~/trading/freqtrade/start-dry-run.sh"
alias trading-jupyter="source ~/trading/trading-env/bin/activate && jupyter lab --notebook-dir=~/trading/research --no-browser --ip=0.0.0.0"
'

RC_FILE="${HOME}/.zshrc"
[[ ! -f "${RC_FILE}" ]] && RC_FILE="${HOME}/.bashrc"

if ! grep -q "Trading Aliases" "${RC_FILE}" 2>/dev/null; then
  echo "${ALIAS_BLOCK}" >> "${RC_FILE}"
  log_ok "Trading aliases added to ${RC_FILE}"
else
  log_skip "Trading aliases (already in ${RC_FILE})"
fi

# ---------------------------------------------------------------------------
# 13. Completion Summary
# ---------------------------------------------------------------------------
log_section "Trading Setup Complete"

print_status() {
  local label="$1"
  local check="$2"
  if eval "${check}" &>/dev/null 2>&1; then
    echo -e "  ${GREEN}✅${RESET}  ${label}"
  else
    echo -e "  ${YELLOW}⚠️ ${RESET}  ${label}"
  fi
}

echo -e "${BOLD}Python Packages (${TRADING_ENV}):${RESET}"
print_status "ccxt"             "${TRADING_ENV}/bin/python -c 'import ccxt'"
print_status "yfinance"         "${TRADING_ENV}/bin/python -c 'import yfinance'"
print_status "pandas-ta"        "${TRADING_ENV}/bin/python -c 'import pandas_ta'"
print_status "backtrader"       "${TRADING_ENV}/bin/python -c 'import backtrader'"
print_status "vectorbt"         "${TRADING_ENV}/bin/python -c 'import vectorbt'"
print_status "scikit-learn"     "${TRADING_ENV}/bin/python -c 'import sklearn'"
print_status "streamlit"        "${TRADING_ENV}/bin/python -c 'import streamlit'"
print_status "plotly"           "${TRADING_ENV}/bin/python -c 'import plotly'"

echo ""
echo -e "${BOLD}Infrastructure:${RESET}"
print_status "Redis"            "redis-cli ping 2>/dev/null | grep -q PONG"
print_status "PostgreSQL"       "pg_isready -q 2>/dev/null"

echo ""
echo -e "${BOLD}Project Structure:${RESET}"
echo -e "  ${CYAN}${TRADING_DIR}/${RESET}"
echo -e "  ├── trading-env/     Python venv"
echo -e "  ├── freqtrade/       Bot + config"
echo -e "  ├── strategies/      $(ls "${STRATEGIES_DIR}" 2>/dev/null | wc -l) strategy files"
echo -e "  ├── research/        $(ls "${RESEARCH_DIR}"/*.ipynb 2>/dev/null | wc -l) notebooks"
echo -e "  ├── data/            OHLCV storage"
echo -e "  ├── backtest-results/"
echo -e "  ├── dashboard/       Streamlit app"
echo -e "  └── scripts/         fetch-data.py  backtest.sh  dashboard.sh  alerts.py"

echo ""
echo -e "${YELLOW}📝 Next steps:${RESET}"
echo -e "  1. Activate venv:   source ${TRADING_ENV}/bin/activate"
echo -e "  2. Configure Freqtrade: freqtrade new-config --config ${FREQTRADE_DIR}/config.json"
echo -e "  3. Start dry run:   ${FREQTRADE_DIR}/start-dry-run.sh"
echo -e "  4. Launch dashboard: trade-dashboard (or ~/trading/scripts/dashboard.sh)"
echo -e "  5. Docker infra:    docker compose -f ${TRADING_DIR}/docker-compose.yml up -d"
echo ""
echo -e "${RED}⚠️  RISK WARNING: Never trade with money you can't afford to lose.${RESET}"
echo -e "${RED}   Always paper-trade (dry-run) before going live.${RESET}"
echo ""
echo -e "${GREEN}${BOLD}✅ Trading setup complete! Reload shell: source ${RC_FILE}${RESET}"
