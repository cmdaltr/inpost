#!/usr/bin/env bash
# PreToolUse (Write|Edit|MultiEdit|NotebookEdit): refuse a write whose new text holds a secret.
# Exit 2 blocks the call and tells Claude why (exit 1 would only warn); exit 0 allows it.
# Scans what is about to be written (from the JSON on stdin), not git's staged diff.
# Uses gitleaks too when it's installed. Placeholders (example, changeme, xxx, your-…) pass.
python3 /dev/fd/3 3<<'PY'
import json, re, subprocess, shutil, sys
try:
    d = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
ti = d.get("tool_input") or {}
parts = [ti.get("content", ""), ti.get("new_string", ""), ti.get("new_source", "")]
parts += [e.get("new_string", "") for e in ti.get("edits") or [] if isinstance(e, dict)]
text = "\n".join(p for p in parts if isinstance(p, str))
if not text.strip():
    sys.exit(0)
PATTERNS = {
    "Anthropic key": r"sk-ant-[A-Za-z0-9_\-]{40,}",
    "OpenAI-style key": r"\bsk-(?:proj-)?[A-Za-z0-9]{40,}",
    "GitHub token": r"\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{36}\b|\bgithub_pat_[A-Za-z0-9_]{60,}",
    "AWS access key": r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b",
    "Slack token": r"\bxox[abposr]-[A-Za-z0-9-]{10,}",
    "Notion token": r"\b(?:ntn_|secret_)[A-Za-z0-9]{40,}",
    "Google API key": r"\bAIza[0-9A-Za-z_\-]{35}\b",
    "private key": r"-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY",
    "JWT": r"\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}",
    "password or token assignment": r"(?i)\b(?:password|passwd|secret|api_?key|token)\b\s*[:=]\s*[\"']([^\"'\s]{12,})[\"']",
}
PLACEHOLDER = re.compile(r"(?i)example|changeme|placeholder|dummy|redacted|your[-_]|<[^>]+>|\$\{|x{6,}|\*{4,}|test")
for name, pat in PATTERNS.items():
    for m in re.finditer(pat, text):
        value = m.group(1) if m.groups() else m.group(0)
        if PLACEHOLDER.search(value):
            continue
        print(f"secret-scan: blocked: the new text contains something that looks like a {name} "
              f"({value[:6]}…). Use an environment variable or the Keychain instead.", file=sys.stderr)
        sys.exit(2)
if shutil.which("gitleaks"):
    r = subprocess.run(["gitleaks", "stdin", "--no-banner", "--redact"], input=text, text=True, capture_output=True)
    if r.returncode == 1:
        print("secret-scan: blocked by gitleaks:\n" + (r.stdout or r.stderr)[-800:], file=sys.stderr)
        sys.exit(2)
sys.exit(0)
PY
