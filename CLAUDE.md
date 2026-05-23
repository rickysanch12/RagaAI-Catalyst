# RagaAI Catalyst - Claude Code Guide

## Project Overview

**RagaAI Catalyst** (v2.1.7.4) is a Python SDK for AI observability, evaluation, and red-teaming. It provides:
- LLM tracing and instrumentation (OpenTelemetry-based)
- Dataset management and evaluation pipelines
- Synthetic data generation
- Guardrails and red-teaming tools
- Prompt management

**Requires Python >=3.10, <=3.13.2**

## Setup

```bash
# Install in dev mode (matches CI)
uv pip install --system -e ".[dev]"
uv pip install --system ruff
uv pip install --system -r tests_requirements.txt

# Or with pip
pip install -e ".[dev]"
pip install ruff
pip install -r tests_requirements.txt
```

## Project Structure

```
ragaai_catalyst/          # Main package
  __init__.py             # Public API surface
  ragaai_catalyst.py      # Core RagaAICatalyst class
  tracer.py (tracers/)    # Tracing entry point
  tracers/
    agentic_tracing/      # Agent trace instrumentation
    exporters/            # OTLP trace exporters
    instrumentators/      # Framework instrumentors
  dataset.py              # Dataset CRUD
  evaluation.py           # Evaluation metrics/pipelines
  experiment.py           # Experiment tracking
  prompt_manager.py       # Prompt versioning
  synthetic_data_generation.py
  guardrails_manager.py / guard_executor.py
  redteaming/

tests/
  test_catalyst/          # All pytest tests
  tests_requirements.txt  # Extra deps for tests

examples/                 # Usage notebooks/scripts
```

## Code Quality (matches CI)

```bash
# Format + lint (CI uses ruff, not black/flake8)
ruff format .
ruff check --fix .

# Type check
mypy ragaai_catalyst/

# Tests
pytest tests/ -v
pytest tests/ -v --cov=ragaai_catalyst --cov-report=term-missing
```

## Key Conventions

- **Formatter**: `ruff format` (line-length 88, target py310)
- **Linter**: `ruff check` — not flake8/black (despite pyproject.toml listing them as dev deps, CI uses ruff)
- **Type hints**: mypy strict mode, `ignore_missing_imports = true`
- **Imports**: isort profile="black", multi_line_output=3

## Environment Variables

Tests need these secrets (set in CI via GitHub secrets):
```
RAGAAI_CATALYST_BASE_URL
RAGAAI_CATALYST_ACCESS_KEY
RAGAAI_CATALYST_SECRET_KEY
RAGAAI_PROJECT_NAME
RAGAAI_DATASET_NAME
OPENAI_API_KEY
ANTHROPIC_API_KEY
GROQ_API_KEY
GOOGLE_API_KEY / GEMINI_API_KEY
```

## Branch

Active development branch: `claude/affectionate-pascal-FUNpG`
Remote: `rickysanch12/RagaAI-Catalyst`
