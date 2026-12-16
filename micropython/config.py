# Non-secret device settings (committed). Secrets go in device_secrets.py,
# which `just mp-push-secrets` generates from the environment.

HOSTNAME = "my-esp32-project"

# GPIO of an onboard LED for the heartbeat, or None to disable.
LED_PIN = None

WIFI_TIMEOUT_S = 20
