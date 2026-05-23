"""
Trading Dashboard — Streamlit
Run: streamlit run dashboard.py
"""

import streamlit as st
import pandas as pd
import numpy as np
import plotly.graph_objects as go
import plotly.express as px
from datetime import datetime, timedelta
import os

st.set_page_config(
    page_title="Trading Dashboard",
    page_icon="📈",
    layout="wide",
    initial_sidebar_state="expanded",
)

# Dark theme styling
st.markdown("""
<style>
    .main { background-color: #1a1b26; color: #a9b1d6; }
    .metric-card {
        background: #24283b; border-radius: 8px;
        padding: 1rem; margin: 0.5rem 0;
    }
    .profit { color: #9ece6a; }
    .loss   { color: #f7768e; }
</style>
""", unsafe_allow_html=True)

# Sidebar
st.sidebar.title("📈 Trading Dashboard")
st.sidebar.markdown("---")
exchange = st.sidebar.selectbox("Exchange", ["Binance", "Coinbase", "Alpaca", "Paper"])
mode     = st.sidebar.radio("Mode", ["Live", "Dry Run", "Backtest"])
symbol   = st.sidebar.text_input("Symbol", "BTC/USDT")
tf       = st.sidebar.selectbox("Timeframe", ["1m","5m","15m","1h","4h","1d"])
st.sidebar.markdown("---")
st.sidebar.info("API Keys: set in ~/.config/ai-keys.sh")

# Header
col1, col2, col3, col4, col5 = st.columns(5)
with col1:
    st.metric("Portfolio", "$12,450.00", "+$320.50 (2.64%)")
with col2:
    st.metric("Today P&L", "+$145.20", "+1.18%")
with col3:
    st.metric("Open Trades", "3", "")
with col4:
    st.metric("Win Rate", "64.2%", "+2.1%")
with col5:
    st.metric("Sharpe Ratio", "1.87", "+0.12")

st.markdown("---")

# Chart area
tab1, tab2, tab3, tab4 = st.tabs(["📊 Chart", "🤖 Strategies", "📉 Backtest", "⚙️ Config"])

with tab1:
    # Generate demo OHLCV data
    n = 200
    dates = pd.date_range(end=datetime.now(), periods=n, freq="1h")
    np.random.seed(42)
    close  = 45000 + np.cumsum(np.random.randn(n) * 200)
    high   = close + np.abs(np.random.randn(n) * 100)
    low    = close - np.abs(np.random.randn(n) * 100)
    open_  = close + np.random.randn(n) * 50
    volume = np.abs(np.random.randn(n) * 1e8)

    fig = go.Figure(data=[
        go.Candlestick(x=dates, open=open_, high=high, low=low, close=close,
                       increasing_line_color="#9ece6a", decreasing_line_color="#f7768e"),
    ])
    fig.add_trace(go.Bar(x=dates, y=volume, name="Volume",
                         marker_color="#7aa2f7", opacity=0.3, yaxis="y2"))

    # Moving averages
    ma20 = pd.Series(close).rolling(20).mean()
    ma50 = pd.Series(close).rolling(50).mean()
    fig.add_trace(go.Scatter(x=dates, y=ma20, name="MA20", line=dict(color="#e0af68", width=1)))
    fig.add_trace(go.Scatter(x=dates, y=ma50, name="MA50", line=dict(color="#7dcfff", width=1)))

    fig.update_layout(
        template="plotly_dark", paper_bgcolor="#1a1b26", plot_bgcolor="#1a1b26",
        xaxis_rangeslider_visible=False, height=500,
        title=f"{symbol} — {tf} — {exchange} ({mode})",
        yaxis2=dict(overlaying="y", side="right", showgrid=False),
    )
    st.plotly_chart(fig, use_container_width=True)

with tab2:
    st.subheader("Active Strategies")
    strategies = pd.DataFrame({
        "Strategy": ["EMA_Cross", "RSI_Divergence", "BB_Squeeze"],
        "Status":   ["Running", "Running", "Paused"],
        "Trades":   [24, 12, 8],
        "Win%":     [66.7, 58.3, 75.0],
        "P&L":      ["+$842", "+$234", "+$156"],
        "Drawdown": ["-3.2%", "-5.1%", "-1.8%"],
    })
    st.dataframe(strategies, use_container_width=True)

    st.subheader("Open Positions")
    positions = pd.DataFrame({
        "Symbol":  ["BTC/USDT", "ETH/USDT", "SOL/USDT"],
        "Side":    ["Long", "Long", "Short"],
        "Entry":   [44200, 2850, 145.50],
        "Current": [45100, 2920, 142.30],
        "P&L":     ["+$900", "+$70", "+$32"],
        "P&L%":    ["+2.04%", "+2.46%", "+2.20%"],
    })
    st.dataframe(positions, use_container_width=True)

with tab3:
    st.subheader("Backtest Results")
    col_a, col_b = st.columns(2)
    with col_a:
        st.metric("Total Return", "+142.3%")
        st.metric("Annual Return", "+47.8%")
        st.metric("Max Drawdown", "-18.4%")
    with col_b:
        st.metric("Sharpe Ratio", "2.14")
        st.metric("Total Trades", "384")
        st.metric("Profit Factor", "2.87")

    # Equity curve
    eq = 10000 * (1 + np.cumsum(np.random.randn(365) * 0.003))
    fig2 = go.Figure()
    fig2.add_trace(go.Scatter(
        x=pd.date_range(end=datetime.now(), periods=365, freq="1D"),
        y=eq, fill="tozeroy", line=dict(color="#9ece6a"),
        fillcolor="rgba(158,206,106,0.1)", name="Equity"
    ))
    fig2.update_layout(template="plotly_dark", paper_bgcolor="#1a1b26",
                       plot_bgcolor="#1a1b26", title="Equity Curve", height=350)
    st.plotly_chart(fig2, use_container_width=True)

with tab4:
    st.subheader("Configuration")
    st.code("""
# Set these environment variables in ~/.config/ai-keys.sh:

BINANCE_API_KEY=your_key_here
BINANCE_SECRET_KEY=your_secret_here
ALPACA_API_KEY=your_key_here
ALPACA_SECRET_KEY=your_secret_here

# Start trading stack:
cd ~/trading
docker compose -f ../wsl-setup/configs/docker-compose.trading.yml up -d
    """, language="bash")
    st.info("Dashboard is in demo mode. Connect real API keys to go live.")

if __name__ == "__main__":
    pass
