"""
Elite AI Research Agent
Combines Claude + web search + arXiv + code execution
Run: python research-agent.py "your research question"
"""

import os
import sys
import asyncio
from datetime import datetime
from typing import Optional

try:
    import anthropic
    from rich.console import Console
    from rich.panel import Panel
    from rich.markdown import Markdown
    from rich.progress import Progress, SpinnerColumn, TextColumn
except ImportError:
    print("Install deps: pip install anthropic rich")
    sys.exit(1)

console = Console()

SYSTEM_PROMPT = """You are an elite AI research agent with access to the latest knowledge.
You are precise, thorough, and cite your reasoning.
When writing code, you produce clean, commented, production-ready code.
For research tasks, you structure findings clearly with sections.
For security research, you focus on educational and defensive applications."""

TOOLS = [
    {
        "name": "web_search",
        "description": "Search the web for current information",
        "input_schema": {
            "type": "object",
            "properties": {
                "query": {"type": "string", "description": "Search query"},
                "num_results": {"type": "integer", "default": 5}
            },
            "required": ["query"]
        }
    },
    {
        "name": "run_python",
        "description": "Execute Python code and return output",
        "input_schema": {
            "type": "object",
            "properties": {
                "code": {"type": "string", "description": "Python code to execute"},
            },
            "required": ["code"]
        }
    },
    {
        "name": "arxiv_search",
        "description": "Search arXiv for academic papers",
        "input_schema": {
            "type": "object",
            "properties": {
                "query": {"type": "string"},
                "max_results": {"type": "integer", "default": 5}
            },
            "required": ["query"]
        }
    },
    {
        "name": "read_file",
        "description": "Read a local file",
        "input_schema": {
            "type": "object",
            "properties": {"path": {"type": "string"}},
            "required": ["path"]
        }
    },
    {
        "name": "write_file",
        "description": "Write content to a file",
        "input_schema": {
            "type": "object",
            "properties": {
                "path": {"type": "string"},
                "content": {"type": "string"}
            },
            "required": ["path", "content"]
        }
    }
]


def handle_tool(name: str, inputs: dict) -> str:
    """Execute a tool call."""
    if name == "web_search":
        try:
            from duckduckgo_search import DDGS
            results = []
            with DDGS() as ddgs:
                for r in ddgs.text(inputs["query"], max_results=inputs.get("num_results", 5)):
                    results.append(f"**{r['title']}**\n{r['href']}\n{r['body'][:300]}\n")
            return "\n---\n".join(results) if results else "No results found."
        except ImportError:
            return "web_search unavailable: pip install duckduckgo-search"

    elif name == "run_python":
        import subprocess, tempfile
        with tempfile.NamedTemporaryFile(mode="w", suffix=".py", delete=False) as f:
            f.write(inputs["code"])
            fname = f.name
        try:
            result = subprocess.run(
                ["python3", fname], capture_output=True, text=True, timeout=30
            )
            out = result.stdout or ""
            err = result.stderr or ""
            return f"STDOUT:\n{out}\nSTDERR:\n{err}" if err else out
        except subprocess.TimeoutExpired:
            return "Execution timed out (30s limit)"
        finally:
            os.unlink(fname)

    elif name == "arxiv_search":
        try:
            import arxiv
            client = arxiv.Client()
            search = arxiv.Search(query=inputs["query"], max_results=inputs.get("max_results", 5))
            results = []
            for paper in client.results(search):
                results.append(
                    f"**{paper.title}** ({paper.published.strftime('%Y-%m-%d')})\n"
                    f"Authors: {', '.join(a.name for a in paper.authors[:3])}\n"
                    f"URL: {paper.pdf_url}\n"
                    f"Abstract: {paper.summary[:300]}..."
                )
            return "\n---\n".join(results) if results else "No papers found."
        except ImportError:
            return "arxiv_search unavailable: pip install arxiv"

    elif name == "read_file":
        try:
            with open(os.path.expanduser(inputs["path"])) as f:
                return f.read()
        except Exception as e:
            return f"Error: {e}"

    elif name == "write_file":
        try:
            path = os.path.expanduser(inputs["path"])
            os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
            with open(path, "w") as f:
                f.write(inputs["content"])
            return f"Written to {path}"
        except Exception as e:
            return f"Error: {e}"

    return f"Unknown tool: {name}"


def research(query: str, model: str = "claude-opus-4-7") -> None:
    """Run the research agent."""
    api_key = os.environ.get("ANTHROPIC_API_KEY")
    if not api_key:
        console.print("[red]Set ANTHROPIC_API_KEY in ~/.config/ai-keys.sh[/red]")
        return

    client = anthropic.Anthropic(api_key=api_key)
    messages = [{"role": "user", "content": query}]

    console.print(Panel(f"[bold #7aa2f7]Research Agent[/bold #7aa2f7]\n{query}",
                         border_style="#3b4261"))
    console.print()

    iteration = 0
    max_iterations = 10

    while iteration < max_iterations:
        iteration += 1
        with Progress(SpinnerColumn(), TextColumn("[progress.description]{task.description}"),
                      console=console, transient=True) as progress:
            task = progress.add_task(f"Thinking (turn {iteration})...", total=None)

            response = client.messages.create(
                model=model,
                max_tokens=4096,
                system=SYSTEM_PROMPT,
                tools=TOOLS,
                messages=messages,
            )

        # Collect tool uses and text
        tool_uses = [b for b in response.content if b.type == "tool_use"]
        text_blocks = [b for b in response.content if b.type == "text"]

        # Print any text
        for block in text_blocks:
            if block.text.strip():
                console.print(Markdown(block.text))

        # If no tool uses, we're done
        if not tool_uses or response.stop_reason == "end_turn":
            break

        # Execute tools
        messages.append({"role": "assistant", "content": response.content})
        tool_results = []
        for tu in tool_uses:
            console.print(f"[dim #565f89]→ {tu.name}({list(tu.input.keys())})[/dim #565f89]")
            result = handle_tool(tu.name, tu.input)
            tool_results.append({
                "type": "tool_result",
                "tool_use_id": tu.id,
                "content": result[:4000],  # truncate
            })

        messages.append({"role": "user", "content": tool_results})

    console.print(f"\n[dim]Completed in {iteration} turns — {datetime.now().strftime('%H:%M:%S')}[/dim]")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        console.print("[yellow]Usage: python research-agent.py 'your question'[/yellow]")
        console.print("Examples:")
        console.print("  python research-agent.py 'Latest advances in LLM reasoning 2024'")
        console.print("  python research-agent.py 'Write a Python script to fetch BTC price'")
        console.print("  python research-agent.py 'Explain OWASP Top 10 vulnerabilities'")
        sys.exit(0)

    query = " ".join(sys.argv[1:])
    research(query)
