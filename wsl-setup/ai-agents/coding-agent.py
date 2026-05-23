"""
Elite AI Coding Agent
Reads codebase, writes/edits files, runs tests, iterates until green
Run: python coding-agent.py "implement a FastAPI endpoint for user auth"
"""

import os
import sys
import subprocess
import glob
from pathlib import Path
from typing import Optional

try:
    import anthropic
    from rich.console import Console
    from rich.panel import Panel
    from rich.syntax import Syntax
    from rich.markdown import Markdown
except ImportError:
    print("Install deps: pip install anthropic rich")
    sys.exit(1)

console = Console()

SYSTEM_PROMPT = """You are an elite software engineer.
Rules:
- Write production-quality code with proper error handling
- Follow existing code style and conventions in the project
- Write tests for new functionality
- Make minimal changes — don't refactor unless asked
- When editing files, always read them first
- Run tests after implementing to verify correctness
- Explain what you're doing concisely"""

TOOLS = [
    {
        "name": "read_file",
        "description": "Read file contents",
        "input_schema": {
            "type": "object",
            "properties": {"path": {"type": "string"}},
            "required": ["path"]
        }
    },
    {
        "name": "write_file",
        "description": "Write/create a file with given content",
        "input_schema": {
            "type": "object",
            "properties": {
                "path":    {"type": "string"},
                "content": {"type": "string"}
            },
            "required": ["path", "content"]
        }
    },
    {
        "name": "edit_file",
        "description": "Replace exact string in a file",
        "input_schema": {
            "type": "object",
            "properties": {
                "path":       {"type": "string"},
                "old_string": {"type": "string"},
                "new_string": {"type": "string"}
            },
            "required": ["path", "old_string", "new_string"]
        }
    },
    {
        "name": "run_command",
        "description": "Run a shell command (tests, linters, installs)",
        "input_schema": {
            "type": "object",
            "properties": {
                "command": {"type": "string"},
                "cwd":     {"type": "string", "default": "."}
            },
            "required": ["command"]
        }
    },
    {
        "name": "list_files",
        "description": "List files matching a glob pattern",
        "input_schema": {
            "type": "object",
            "properties": {
                "pattern": {"type": "string", "default": "**/*"},
                "cwd":     {"type": "string", "default": "."}
            }
        }
    },
    {
        "name": "search_code",
        "description": "Search for text in code files using grep",
        "input_schema": {
            "type": "object",
            "properties": {
                "pattern": {"type": "string"},
                "path":    {"type": "string", "default": "."},
                "file_pattern": {"type": "string", "default": "*"}
            },
            "required": ["pattern"]
        }
    }
]


def handle_tool(name: str, inputs: dict) -> str:
    if name == "read_file":
        try:
            p = Path(inputs["path"]).expanduser()
            return p.read_text(encoding="utf-8")
        except Exception as e:
            return f"Error: {e}"

    elif name == "write_file":
        try:
            p = Path(inputs["path"]).expanduser()
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(inputs["content"], encoding="utf-8")
            console.print(f"  [green]✓ Wrote[/green] {p}")
            return f"Written {p} ({len(inputs['content'])} chars)"
        except Exception as e:
            return f"Error: {e}"

    elif name == "edit_file":
        try:
            p = Path(inputs["path"]).expanduser()
            content = p.read_text(encoding="utf-8")
            if inputs["old_string"] not in content:
                return f"Error: old_string not found in {p}"
            new_content = content.replace(inputs["old_string"], inputs["new_string"], 1)
            p.write_text(new_content, encoding="utf-8")
            console.print(f"  [green]✓ Edited[/green] {p}")
            return f"Edited {p}"
        except Exception as e:
            return f"Error: {e}"

    elif name == "run_command":
        try:
            result = subprocess.run(
                inputs["command"], shell=True, capture_output=True,
                text=True, timeout=60, cwd=inputs.get("cwd", ".")
            )
            out = result.stdout[-3000:] if result.stdout else ""
            err = result.stderr[-2000:] if result.stderr else ""
            status = "✓" if result.returncode == 0 else "✗"
            console.print(f"  [{('green' if result.returncode == 0 else 'red')}]{status}[/] $ {inputs['command'][:80]}")
            return f"Exit: {result.returncode}\n{out}\n{err}"
        except subprocess.TimeoutExpired:
            return "Command timed out (60s)"
        except Exception as e:
            return f"Error: {e}"

    elif name == "list_files":
        cwd = inputs.get("cwd", ".")
        pattern = inputs.get("pattern", "**/*")
        try:
            files = [str(p) for p in Path(cwd).glob(pattern)
                     if p.is_file() and ".git" not in str(p) and "node_modules" not in str(p)
                     and "__pycache__" not in str(p)]
            return "\n".join(sorted(files)[:200])
        except Exception as e:
            return f"Error: {e}"

    elif name == "search_code":
        try:
            cmd = f"grep -rn --include='{inputs.get('file_pattern','*')}' {inputs['pattern']!r} {inputs.get('path','.')}"
            result = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=15)
            return result.stdout[:4000] or "No matches found."
        except Exception as e:
            return f"Error: {e}"

    return f"Unknown tool: {name}"


def code(task: str, model: str = "claude-opus-4-7", cwd: Optional[str] = None) -> None:
    api_key = os.environ.get("ANTHROPIC_API_KEY")
    if not api_key:
        console.print("[red]Set ANTHROPIC_API_KEY[/red]")
        return

    client = anthropic.Anthropic(api_key=api_key)

    # Add cwd context
    cwd_info = f"\nWorking directory: {cwd or os.getcwd()}" if cwd else ""
    messages = [{"role": "user", "content": task + cwd_info}]

    console.print(Panel(f"[bold #7aa2f7]Coding Agent[/bold #7aa2f7]\n{task}", border_style="#3b4261"))

    for i in range(15):
        response = client.messages.create(
            model=model,
            max_tokens=8096,
            system=SYSTEM_PROMPT,
            tools=TOOLS,
            messages=messages,
        )

        tool_uses  = [b for b in response.content if b.type == "tool_use"]
        text_blocks = [b for b in response.content if b.type == "text"]

        for block in text_blocks:
            if block.text.strip():
                console.print(Markdown(block.text))

        if not tool_uses or response.stop_reason == "end_turn":
            break

        messages.append({"role": "assistant", "content": response.content})
        results = []
        for tu in tool_uses:
            console.print(f"[dim #565f89]→ {tu.name}[/dim #565f89]", end=" ")
            result = handle_tool(tu.name, tu.input)
            results.append({"type": "tool_result", "tool_use_id": tu.id,
                            "content": result[:6000]})
        messages.append({"role": "user", "content": results})

    console.print(f"\n[dim]Done — {i+1} turns[/dim]")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        console.print("[yellow]Usage: python coding-agent.py 'task description' [cwd][/yellow]")
        console.print("Examples:")
        console.print("  python coding-agent.py 'add input validation to the user endpoint'")
        console.print("  python coding-agent.py 'fix the failing tests' ~/myproject")
        sys.exit(0)

    task = sys.argv[1]
    cwd  = sys.argv[2] if len(sys.argv) > 2 else None
    if cwd:
        os.chdir(os.path.expanduser(cwd))
    code(task, cwd=cwd)
