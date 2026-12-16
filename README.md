# ESP32-Project-Template

ESP32 project with ESPHome and MicroPython. Run `just` to list all commands.

## About this template

> Delete this section once you have set up your project.

A plain starter repo for ESP32 projects. Copy it and edit a few values by hand; there
is no generator. It includes both **ESPHome** and **MicroPython**, and either one can be
removed if not needed.

Tooling: uv (Python deps), mise (tools, env, secrets), just (commands), SOPS/age (encrypted secrets)
and pre-commit with gitleaks. Secrets should live in a flat, encrypted `secrets.sops.yaml` that mise
loads as environment variables.

### What's included

```text
.sops.yaml                 SOPS recipients (age public keys)
secrets.sops.yaml.example  all secrets the project expects, with placeholder values
.env.example               all non-secret settings the project expects, without values
.gitignore                 deny all dotfiles, then allowlist; hard-deny plaintext secrets
.pre-commit-config.yaml    gitleaks, SOPS/age encryption checks, ruff
mise.toml                  tools, settings (port, chip, firmware), secrets.sops.yaml as env vars
pyproject.toml             Python deps for ESPHome and MicroPython, ruff config
justfile                   all commands, in sections: setup, secrets, device, ESPHome, MicroPython
scripts/                   Bash scripts for MicroPython flash and deploy
esphome/device.yaml        ESPHome configuration
micropython/               MicroPython code (boot.py, main.py, config.py)
notes/                     NOTES.md (hardware, wiring, etc.) and TODO.md
LICENSE                    MIT license of this template
```

### Create a new project

```bash
git clone --depth 1 <url-of-this-template> my-device
cd my-device && rm -rf .git && git init
```

Then edit by hand:

| What | Where |
|:--|:--|
| Project name `my-esp32-project` | `pyproject.toml`, `mise.toml` (central secrets path), `esphome/device.yaml` (`name`, `friendly_name`), `micropython/config.py` (`HOSTNAME`). Also give this README your project's title. |
| age public keys | `.sops.yaml` |
| Chip and serial port | `mise.toml` (`ESP_CHIP`, `ESP_PORT`) |
| ESPHome board | `esphome/device.yaml` (`board`, `variant`) |
| MicroPython firmware URL, SHA256 and flash offset | `mise.toml` (`MP_FIRMWARE_URL`, `MP_FIRMWARE_SHA256`, `MP_FLASH_OFFSET`) |
| Stubs package for other chips (e.g. ESP32-S3) | `pyproject.toml`, dev group |

### If not using ESPHome

- Delete `esphome/`.
- `justfile`: delete the ESPHome section.
- `secrets.sops.yaml.example`: delete the "ESPHome only" block. In an existing project,
  also remove the two keys with `just secrets-edit`.
- `pyproject.toml`: remove `esphome` and give `esptool` a lower bound, e.g. `"esptool>=5.3"`.

### If not using MicroPython

- Delete `micropython/`.
- `justfile`: delete the MicroPython section.
- Delete `scripts/mp-*.sh`.
- `mise.toml` and `.env.example`: remove the `MP_*` lines.
- `pyproject.toml`: remove `esptool` and `mpremote` (ESPHome brings its own esptool) and
  `micropython-esp32-stubs` from the dev group.

## Prerequisites (once per machine)

- Linux only (serial devices under `/dev`, the `dialout` group, GNU coreutils).
- Install [mise](https://mise.jdx.dev); it provides uv, just, sops and age.
- `curl` and `python3` must be on the system.

```bash
# ~/.bashrc
export SECRETS_HOME="$HOME/secrets"
export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"   # used by sops and mise
eval "$(mise activate bash)"
```

- Serial port access: `sudo usermod -aG dialout "$USER"`, then log out and back in.

## First steps

```bash
mise trust     # allow this project's mise.toml
mise install   # uv, just, sops, age (just must exist before `just setup`)
just setup     # Python deps, uv.lock, git hooks
```

Commit `uv.lock` and `mise.lock` after the first `just setup`.

Create the secrets file from the example. This encrypts the placeholders right away, so
real values never touch the disk in plaintext:

```bash
sops encrypt --filename-override secrets.sops.yaml secrets.sops.yaml.example > secrets.sops.yaml
just secrets-edit    # enter the real values
```

Don't `cp` the example to `secrets.sops.yaml`. That creates a plaintext file under the
encrypted name.

Values to enter with `just secrets-edit`:

- `WIFI_IOT_SSID`, `WIFI_IOT_PSK`
- `ESP_API_KEY`: output of `openssl rand -base64 32`
- `ESP_OTA_PASSWORD`: output of `openssl rand -hex 16`

To keep the secrets in the central secrets repo instead, see
[Central secrets file](#central-secrets-file).

## ESPHome

```bash
just esphome-config     # validate esphome/device.yaml
just esphome-run        # compile and flash over USB
just esphome-logs       # serial logs
just esphome-run OTA    # later updates over WiFi
```

## MicroPython

1. Pick a firmware release on <https://micropython.org/download/> (board `ESP32_GENERIC`,
   `ESP32_GENERIC_S3`, …) and set `MP_FIRMWARE_URL` in `mise.toml`.
2. `just mp-flash` downloads it and prints its SHA256. Check it, then set `MP_FIRMWARE_SHA256`.
3. Run `just mp-flash` again to erase the board and write the firmware.

```bash
just mp-push-secrets   # device_secrets.py from env -> board (never stored in the repo)
just mp-deploy         # copy micropython/ to the board and reset
just mp-repl           # interactive REPL (exit: Ctrl-])
```

## Serial port

The port defaults to `/dev/ttyUSB0` (`mise.toml`). To use another one on this machine, put
it in `mise.local.toml`:

```toml
[env]
ESP_PORT = "/dev/ttyACM0"
```

Every device recipe also takes the port as an argument, e.g. `just mp-repl /dev/ttyACM0`.

## Secrets

All secrets live in flat `secrets.sops.yaml` files. Top-level keys are the environment variable names.
Values are encrypted, keys stay readable. mise loads up to two files (see `mise.toml`):

1. `$SECRETS_HOME/secrets/projects/my-esp32-project/secrets.sops.yaml` in the central secrets repo
2. `secrets.sops.yaml` in the project directory, committed with the project

Use either one or both. A missing file is skipped. If both define the same key, the local
file wins.

mise decrypts the files when you `cd` into the project (or with `mise exec --`) and passes
the values on as environment variables. ESPHome reads them with `!env_var`, so a plaintext
`secrets.yaml` never exists. `just mp-push-secrets` writes the WiFi values to
`device_secrets.py` on the board.
Without mise: `sops exec-env secrets.sops.yaml 'just esphome-run'`.

### Central secrets file

Create and edit it inside the central repo, so that repo's own `.sops.yaml` (its recipients)
applies, not the project's:

```bash
cd "$SECRETS_HOME"
mkdir -p secrets/projects/my-esp32-project
sops encrypt --filename-override secrets/projects/my-esp32-project/secrets.sops.yaml \
  /path/to/project/secrets.sops.yaml.example > secrets/projects/my-esp32-project/secrets.sops.yaml
sops edit secrets/projects/my-esp32-project/secrets.sops.yaml
```

`just secrets-edit` only edits the local file.

### Pitfalls

- **Strict mode:** if mise can't decrypt a file (no key, wrong key), it stops. This applies
  to both files: a central file you can't decrypt blocks the project even if the local file
  is fine. On a machine without the key, put `[settings]` with `sops.strict = false` into
  `mise.local.toml` (gitignored). A missing file is simply skipped.
- **`redact` is no protection.** It only masks mise output. `mise env` and `mise exec`
  print plaintext.
- **Firmware and board contain the secrets.** ESPHome's build folder (`.esphome/`) holds them
  in plaintext, and on the board they sit unencrypted in flash (including MicroPython's
  `device_secrets.py`) unless flash encryption is enabled. Don't share firmware files, and
  treat a lost or discarded board as a leaked WiFi password.
- **Keep the file flat and named `.yaml`.** Nested values or a `.yml` ending don't load as env vars.
