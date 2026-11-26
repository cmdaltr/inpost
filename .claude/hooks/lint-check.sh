#!/usr/bin/env bash
# PostToolUse (Write|Edit|MultiEdit): run ruff on the Python file just written. Never blocks.
FILE=$(python3 -c 'import json,sys
try: print((json.load(sys.stdin).get("tool_input") or {}).get("file_path",""))
except ValueError: pass' 2>/dev/null)
[[ -n "$FILE" && "$FILE" == *.py && -f "$FILE" ]] || exit 0
command -v ruff >/dev/null 2>&1 && ruff check --quiet -- "$FILE" 2>&1
exit 0
