#!/usr/bin/env bash
# Fails when committed .opencode/agents/ differ from what .opencode/build.sh
# generates from agents/. Fix: run `cd .opencode && bash build.sh` and commit.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/.opencode"
bash build.sh >/dev/null
cd "$ROOT"
if ! git diff --quiet -- .opencode/agents || [ -n "$(git ls-files --others --exclude-standard -- .opencode/agents)" ]; then
  echo "FAIL: .opencode/agents/ drifted from agents/ — run: cd .opencode && bash build.sh, then commit" >&2
  git --no-pager diff --stat -- .opencode/agents >&2
  git ls-files --others --exclude-standard -- .opencode/agents >&2
  exit 1
fi
echo "PASS: .opencode/agents/ matches build.sh output"
