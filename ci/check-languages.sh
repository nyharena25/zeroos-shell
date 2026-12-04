#!/usr/bin/env bash
# Language rule (AGENTS.md section 3 item 5, OS-55, test V-45): system code in C, C++, Rust or Go;
# Python only inside ZeroAI's sandboxed workers (ZeroAI/workers/), so never in zeroos-shell.
# Usage: ci/check-languages.sh   (checks every tracked file)
# Exit: 0 pass, 1 a Python file is tracked.
set -euo pipefail

found=$(git ls-files -- '*.py' '*.pyw' '*.pyi')
if [[ -n $found ]]; then
  echo "V-45: Python is allowed only in ZeroAI/workers/; tracked here:"
  echo "$found"
  exit 1
fi
echo "languages: ok (no Python file tracked)"
