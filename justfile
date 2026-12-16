# Run `just` to list all recipes.
# Settings and secrets come from mise (mise.toml), so run this inside an
# activated mise shell (`eval "$(mise activate bash)"` in ~/.bashrc).
#
# Not using ESPHome or MicroPython? Delete its section at the end of this file.


set shell := ["bash", "-euo", "pipefail", "-c"]

port := env("ESP_PORT", "/dev/ttyUSB0")
chip := env("ESP_CHIP", "esp32")

default:
    @just --list --unsorted

# ----- setup ------------------------------------------------------------------

# Install tools and dependencies, create uv.lock on first run, install git hooks
setup:
    mise install
    test -f uv.lock || uv lock
    uv sync --locked
    uv run pre-commit install

# Upgrade Python dependencies within the constraints in pyproject.toml
upgrade:
    uv lock --upgrade
    uv sync --locked

# Lint, format check and pre-commit hooks on all files
check:
    uv lock --check
    uv run ruff check .
    uv run ruff format --check .
    uv run pre-commit run --all-files

# Auto-fix lint findings and format Python files
fix:
    uv run ruff check --fix .
    uv run ruff format .


# ----- secrets ----------------------------------------------------------------

# Edit secrets.sops.yaml in $EDITOR (decrypted only in memory/temp by sops)
secrets-edit:
    sops edit secrets.sops.yaml


# ----- device -----------------------------------------------------------------

# List connected serial devices
ports:
    ls -l /dev/serial/by-id/ 2>/dev/null || ls /dev/ttyUSB* /dev/ttyACM* 2>/dev/null || echo "No serial devices found"

# Show chip info of the connected board
chip-info port=port:
    uv run esptool --port {{ port }} chip-id

# Erase the whole flash
erase port=port:
    uv run esptool --chip {{ chip }} --port {{ port }} erase-flash


# ----- ESPHome ----------------------------------------------------------------
# Delete this section, esphome/ and the ESP_* secrets if you don't use ESPHome.

esphome_config := "esphome/device.yaml"

# Validate the ESPHome configuration
esphome-config:
    uv run esphome config {{ esphome_config }}

# Compile the firmware
esphome-compile:
    uv run esphome compile {{ esphome_config }}

# Compile and upload. First time via USB; afterwards `just esphome-run OTA`
esphome-run device=port:
    uv run esphome run {{ esphome_config }} --device {{ device }}

# Show device logs (serial port or OTA)
esphome-logs device=port:
    uv run esphome logs {{ esphome_config }} --device {{ device }}

# Remove ESPHome build files
esphome-clean:
    uv run esphome clean {{ esphome_config }}


# ----- MicroPython ------------------------------------------------------------
# Delete this section, micropython/ and scripts/mp-*.sh if you don't use MicroPython
# Firmware settings are in mise.toml (MP_*).

# Download and verify the firmware, then erase the board and flash it
mp-flash port=port:
    scripts/mp-flash.sh {{ port }}

# Write device_secrets.py to the board
mp-push-secrets port=port:
    scripts/mp-push-secrets.sh {{ port }}

# Copy all files from micropython/ to the board and reset it
mp-deploy port=port:
    scripts/mp-deploy.sh {{ port }}

# Run micropython/main.py without copying it (output in the terminal)
mp-run port=port:
    uv run mpremote connect {{ port }} run micropython/main.py

# Open the REPL (exit with Ctrl-])
mp-repl port=port:
    uv run mpremote connect {{ port }} repl

# List files on the board
mp-ls port=port:
    uv run mpremote connect {{ port }} fs ls
