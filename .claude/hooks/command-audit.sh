#!/usr/bin/env bash
# PreToolUse (Bash): log every shell command Claude runs, one line each, to
# ~/.claude/audit/<project>-<YYYYMMDD>.log. Never blocks: always exits 0.
# Claude Code passes the call as JSON on stdin (tool_input.command, cwd), not in environment vars.
LOG_DIR="$HOME/.claude/audit"
mkdir -p "$LOG_DIR" 2>/dev/null || exit 0
python3 /dev/fd/3 "$LOG_DIR" 3<<'PY' 2>/dev/null
import json, os, sys, time
try:
    d = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
ti = d.get("tool_input") or {}
cmd = " ".join(str(ti.get("command", "")).split())          # one line, however long the command
desc = ti.get("description", "")
cwd = d.get("cwd") or os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()
proj = os.path.basename(os.environ.get("CLAUDE_PROJECT_DIR") or cwd) or "unknown"
line = f"{time.strftime('%Y-%m-%dT%H:%M:%S%z')} [{proj}] {cwd} $ {cmd}" + (f"   # {desc}" if desc else "")
with open(os.path.join(sys.argv[1], f"{proj}-{time.strftime('%Y%m%d')}.log"), "a") as fh:
    fh.write(line + "\n")
PY
exit 0
