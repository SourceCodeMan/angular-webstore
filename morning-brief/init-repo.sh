#!/usr/bin/env bash
# Turn this folder into its own GitHub repo. Run from inside the extracted
# `morning-brief/` directory. Requires the GitHub CLI (`gh auth login` once).
set -euo pipefail

REPO_NAME="${1:-morning-brief}"

git init -b main
git add .
git commit -m "Initial commit: Morning Brief podcast kit (n8n + Ollama + Kokoro)"

# Creates the repo under your account, wires origin, and pushes main.
# Private by default (the sample brief contains personal financial detail).
gh repo create "$REPO_NAME" --private --source=. --remote=origin --push

echo "Done → https://github.com/$(gh api user --jq .login)/$REPO_NAME"
