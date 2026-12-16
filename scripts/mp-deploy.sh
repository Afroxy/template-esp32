#!/usr/bin/env bash

# Copy everything in micropython/ to the board's root and reset it.
# Usage: scripts/mp-deploy.sh [port]

set -euo pipefail
cd "$(dirname "$0")/.."

port="${1:-$ESP_PORT}"     # first argument, or ESP_PORT from mise.toml

cd micropython
uv run mpremote connect "$port" fs cp -r * : + reset

