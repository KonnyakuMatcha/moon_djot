#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

moon build playground --target js --release

JS_BUNDLE="$(find _build/js/release/build -name 'moon_djot_playground.js' | head -n 1)"
if [[ -z "$JS_BUNDLE" ]]; then
  echo "error: compiled moon_djot_playground.js not found under _build/js/release/build" >&2
  exit 1
fi

mkdir -p playground/dist
cp playground/index.html playground/dist/index.html
cp "$JS_BUNDLE" playground/dist/playground.js
echo "Built playground/dist/{index.html,playground.js} from $JS_BUNDLE"
