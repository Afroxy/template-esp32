"""Entry point: connect to WiFi, then run the main loop."""

import time

import config
import machine
import network

try:
    import device_secrets
except ImportError:
    device_secrets = None


def connect_wifi():
    if device_secrets is None:
        print("device_secrets.py missing, run: just mp-push-secrets")
        return None

    network.hostname(config.HOSTNAME)
    wlan = network.WLAN(network.STA_IF)
    wlan.active(True)
    if not wlan.isconnected():
        wlan.connect(device_secrets.WIFI_SSID, device_secrets.WIFI_PASSWORD)
        start = time.ticks_ms()
        while not wlan.isconnected():
            if time.ticks_diff(time.ticks_ms(), start) > config.WIFI_TIMEOUT_S * 1000:
                print("WiFi connection timed out")
                return None
            time.sleep_ms(200)
    print("WiFi connected:", wlan.ipconfig("addr4")[0])
    return wlan


def main():
    connect_wifi()
    led = None
    if config.LED_PIN is not None:
        led = machine.Pin(config.LED_PIN, machine.Pin.OUT)
    while True:
        if led is not None:
            led.value(not led.value())
        time.sleep(1)


main()
