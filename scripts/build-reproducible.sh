#!/usr/bin/env bash
# Reproducible build from a clean checkout of this repository:
#   1. install the exact devDependencies from pnpm-lock.yaml (frozen lockfile);
#   2. fetch the pinned Orca author typings when .orca/types is missing;
#   3. rebuild editor/board.html and server/board-server.cjs from source;
#   4. fail if the rebuilt files differ from the committed ones (git diff).
# Does not install or load the plugin into Orca; use a separate clean clone for that
# (see INSTALL.md). Run from anywhere: the script changes into the repository root.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

if command -v pnpm >/dev/null 2>&1; then
  pnpm_cmd=(pnpm)
elif command -v corepack >/dev/null 2>&1; then
  pnpm_cmd=(corepack pnpm)
else
  echo "error: pnpm (or corepack) is required" >&2
  exit 1
fi

"${pnpm_cmd[@]}" install --frozen-lockfile

if [ ! -f .orca/types/tsconfig.json ]; then
  bash scripts/host-types.sh
fi

"${pnpm_cmd[@]}" run build

if ! git diff --quiet -- editor/board.html server/board-server.cjs; then
  echo "error: rebuilt artifacts differ from the committed files:" >&2
  git diff --stat -- editor/board.html server/board-server.cjs >&2
  exit 1
fi

echo "build matches committed artifacts"
if command -v sha256sum >/dev/null 2>&1; then
  sha256sum editor/board.html server/board-server.cjs
else
  shasum -a 256 editor/board.html server/board-server.cjs
fi
