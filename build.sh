#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p site dist target/checks
if [[ -n "${ODIN_ROOT:-}" ]]; then
    export PATH="$ODIN_ROOT:$PATH"
elif ! command -v odin >/dev/null && [[ -x "$HOME/.cache/shoggothcraft/odin/odin" ]]; then
    export ODIN_ROOT="$HOME/.cache/shoggothcraft/odin"
    export PATH="$ODIN_ROOT:$PATH"
fi
export PATH="$PWD/target/bin:$PATH"
odin build game -target:freestanding_wasm32 -no-entry-point -source-code-locations:filename -o:speed -out:site/game.wasm
python3 tools/package.py
