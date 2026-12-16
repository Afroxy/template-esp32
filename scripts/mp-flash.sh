#!/usr/bin/env bash
#
# Download the MicroPython firmware, verify its SHA256, erase and flash.

# Settings come from mise.toml: MP_FIRMWARE_URL, MP_FIRMWARE_SHA256, MP_FLASH_OFFSET,
# ESP_CHIP and ESP_PORT.
#
# Usage: scripts/mp-flash.sh [port]

set -euo pipefail         
cd "$(dirname "$0")/.."   

port="${1:-$ESP_PORT}"     # first argument, or ESP_PORT from mise.toml

if [ -z "$MP_FIRMWARE_URL" ]; then
  echo "Set MP_FIRMWARE_URL in mise.toml"
  exit 1
fi

# 1. Download into firmware/. An existing file is only reused if it matches the pinned MP_FIRMWARE_SHA256.
# Otherwise, download again.
file="firmware/$(basename "$MP_FIRMWARE_URL")"

if [ -f "$file" ] && [ "$(sha256sum "$file" | cut -d' ' -f1)" = "$MP_FIRMWARE_SHA256" ]; then
  echo "Using already downloaded $file"
else
  mkdir -p firmware
  curl --fail --location --proto '=https' --output "$file" "$MP_FIRMWARE_URL"
fi

# 2. Check the SHA256
actual=$(sha256sum "$file" | cut -d' ' -f1)

if [ -z "$MP_FIRMWARE_SHA256" ]; then
  echo "MP_FIRMWARE_SHA256 is not set. SHA256 of the downloaded file:"
  echo "  $actual"
  echo "Check it against a trusted source, then set it in mise.toml."
  exit 1
fi

if [ "$actual" != "$MP_FIRMWARE_SHA256" ]; then
  echo "Checksum mismatch: expected $MP_FIRMWARE_SHA256, got $actual"
  exit 1
fi

# 3. Erase and flash
uv run esptool --chip "$ESP_CHIP" --port "$port" erase-flash
uv run esptool --chip "$ESP_CHIP" --port "$port" --baud 460800 \
  write-flash -z "$MP_FLASH_OFFSET" "$file"