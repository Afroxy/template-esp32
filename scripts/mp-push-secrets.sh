#!/usr/bin/env bash
#
# Write device_secrets.py with the WiFi credentials to the board.
# Values come from env (mise loads them from secrets.sops.yaml). The file goes through
# a private temp file that is deleted right away; it is never stored in the repo.
#
# Usage: scripts/mp-push-secrets.sh [port]

set -euo pipefail
cd "$(dirname "$0")/.."

port="${1:-$ESP_PORT}"     # first argument, or ESP_PORT from mise.toml

if [ -z "${WIFI_IOT_SSID:-}" ] || [ -z "${WIFI_IOT_PSK:-}" ]; then
  echo "WIFI_IOT_SSID or WIFI_IOT_PSK is not set. Is mise active and secrets.sops.yaml set up?"
  exit 1
fi

# Temp file, deleted when the script ends
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

# Python writes the file because repr() quotes any characters in the values safely.
# main.py on the board reads WIFI_SSID and WIFI_PASSWORD.
python3 - > "$tmp" <<'PY'
import os
print("WIFI_SSID =", repr(os.environ["WIFI_IOT_SSID"]))
print("WIFI_PASSWORD =", repr(os.environ["WIFI_IOT_PSK"]))
PY

uv run mpremote connect "$port" fs cp "$tmp" :device_secrets.py

